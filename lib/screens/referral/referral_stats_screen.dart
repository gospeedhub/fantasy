import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../models/points_transaction_model.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';
import '../../models/referral_model.dart';
import '../../utils/responsive.dart';
import 'package:shimmer/shimmer.dart';

class ReferralStatsScreen extends StatelessWidget {
  const ReferralStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    ReferralController referralController;
    try {
      referralController = Get.find<ReferralController>();
    } catch (e) {
      print('ReferralController not available: $e');
      return Scaffold(
        // appBar: const MainAppBar(),
        body: const Center(child: Text('Referral system not available')),
      );
    }

    return Scaffold(
      // appBar: const MainAppBar(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return RefreshIndicator(
            onRefresh: () async {
              referralController.refreshAllData();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.maxContentWidth(context),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      Responsive.responsiveHorizontalPadding(context).left,
                      4, // Top padding fixed to 4px as requested
                      Responsive.responsiveHorizontalPadding(context).right,
                      Responsive.responsiveVerticalPadding(context).bottom,
                    ),
                    child: Obx(() {
                      final stats = referralController.stats.value;
                      final isLoading = referralController.isLoading.value;

                      if (isLoading && stats == null) {
                        return _buildSkeletonLoader(context);
                      }

                      if (stats == null) {
                        return SizedBox(
                          height: constraints.maxHeight * 0.7,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: Responsive.isMobile(context)
                                    ? 64.0
                                    : Responsive.isTablet(context)
                                    ? 72.0
                                    : 80.0,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              SizedBox(
                                height: Responsive.isMobile(context)
                                    ? 16.0
                                    : Responsive.isTablet(context)
                                    ? 20.0
                                    : 24.0,
                              ),
                              Text(
                                'Unable to load referral statistics',
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 18,
                                    tablet: 20,
                                    desktop: 22,
                                  ),
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(
                                height: Responsive.isMobile(context)
                                    ? 8.0
                                    : Responsive.isTablet(context)
                                    ? 10.0
                                    : 12.0,
                              ),
                              Text(
                                'Please check your connection and try again',
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 14,
                                    tablet: 15,
                                    desktop: 16,
                                  ),
                                  color: AppTheme.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(
                                height: Responsive.isMobile(context)
                                    ? 24.0
                                    : Responsive.isTablet(context)
                                    ? 32.0
                                    : 40.0,
                              ),
                              ElevatedButton.icon(
                                onPressed: () {
                                  referralController.isLoading.value = true;
                                  referralController.refreshAllData();
                                },
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.accentColor,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: Responsive.isMobile(context)
                                        ? 24.0
                                        : 32.0,
                                    vertical: Responsive.isMobile(context)
                                        ? 12.0
                                        : 16.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          // Overview Cards
                          Row(
                            children: [
                              Expanded(
                                child: _buildOverviewCard(
                                  icon: Icons.stars,
                                  title: 'Referral Points',
                                  value:
                                      referralController.formattedTotalPoints,
                                  color: Colors.amber,
                                  context: context,
                                ),
                              ),
                              SizedBox(
                                width: Responsive.isMobile(context)
                                    ? 12.0
                                    : Responsive.isTablet(context)
                                    ? 16.0
                                    : 20.0,
                              ),
                              Expanded(
                                child: _buildOverviewCard(
                                  icon: Icons.people,
                                  title: 'Direct Referrals',
                                  value: stats.totalReferrals.toString(),
                                  color: Colors.green,
                                  context: context,
                                  onTap: () =>
                                      Get.toNamed(AppRoutes.referralNetwork),
                                ),
                              ),
                            ],
                          ),

                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 12.0
                                : Responsive.isTablet(context)
                                ? 16.0
                                : 20.0,
                          ),

                          Row(
                            children: [
                              Expanded(
                                child: _buildOverviewCard(
                                  icon: Icons.account_tree,
                                  title: 'Network Size',
                                  value: stats.network.total.toString(),
                                  color: Colors.blue,
                                  context: context,
                                  onTap: () =>
                                      Get.toNamed(AppRoutes.referralNetwork),
                                ),
                              ),

                              if (!Responsive.isMobile(context))
                                const Expanded(child: SizedBox.shrink()),
                            ],
                          ),

                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 16.0
                                : Responsive.isTablet(context)
                                ? 24.0
                                : 32.0,
                          ),

                          // Network Breakdown
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: Responsive.responsivePadding(context),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Network Breakdown',
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 18,
                                        tablet: 20,
                                        desktop: 22,
                                      ),
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                    ),
                                  ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 16.0
                                        : Responsive.isTablet(context)
                                        ? 20.0
                                        : 24.0,
                                  ),

                                  _buildNetworkLevel(
                                    context,
                                    level: 1,
                                    count: stats.network.level1.length,
                                    points: referralController
                                        .getPointsForLevel(1),
                                    color: Colors.green,
                                  ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 8.0
                                        : Responsive.isTablet(context)
                                        ? 10.0
                                        : 12.0,
                                  ),
                                  _buildNetworkLevel(
                                    context,
                                    level: 2,
                                    count: stats.network.level2.length,
                                    points: referralController
                                        .getPointsForLevel(2),
                                    color: Colors.orange,
                                  ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 8.0
                                        : Responsive.isTablet(context)
                                        ? 10.0
                                        : 12.0,
                                  ),
                                  _buildNetworkLevel(
                                    context,
                                    level: 3,
                                    count: stats.network.level3.length,
                                    points: referralController
                                        .getPointsForLevel(3),
                                    color: Colors.blue,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 16.0
                                : Responsive.isTablet(context)
                                ? 24.0
                                : 32.0,
                          ),

                          // Recent Transactions
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: Responsive.responsivePadding(context),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Recent Transactions',
                                        style: GoogleFonts.poppins(
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 18,
                                                tablet: 20,
                                                desktop: 22,
                                              ),
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => _showAllTransactions(
                                          context,
                                          referralController,
                                        ),
                                        child: Text(
                                          'View All',
                                          style: GoogleFonts.poppins(
                                            fontSize:
                                                Responsive.responsiveFontSize(
                                                  context,
                                                  mobile: 14,
                                                  tablet: 15,
                                                  desktop: 16,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 16.0
                                        : Responsive.isTablet(context)
                                        ? 20.0
                                        : 24.0,
                                  ),

                                  if (stats.recentTransactions.isEmpty)
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                          children: [
                                            Icon(
                                              Icons.history,
                                              size: 48,
                                              color: Colors.grey,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'No transactions yet',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    color:
                                                        AppTheme.textSecondary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  else
                                    Column(
                                      children: stats.recentTransactions
                                          .take(5)
                                          .map(
                                            (transaction) =>
                                                _buildTransactionItem(
                                                  context,
                                                  transaction,
                                                ),
                                          )
                                          .toList(),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 24.0
                                : Responsive.isTablet(context)
                                ? 32.0
                                : 40.0,
                          ),

                          // Recent Referrals
                          if (stats.recentReferrals.isNotEmpty) ...[
                            Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Padding(
                                padding: Responsive.responsivePadding(context),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Recent Referrals',
                                      style: GoogleFonts.poppins(
                                        fontSize: Responsive.responsiveFontSize(
                                          context,
                                          mobile: 18,
                                          tablet: 20,
                                          desktop: 22,
                                        ),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(
                                      height: Responsive.isMobile(context)
                                          ? 16.0
                                          : Responsive.isTablet(context)
                                          ? 20.0
                                          : 24.0,
                                    ),

                                    Column(
                                      children: stats.recentReferrals
                                          .take(5)
                                          .map(
                                            (referral) => _buildReferralItem(
                                              referral,
                                              context,
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(
                              height: Responsive.isMobile(context)
                                  ? 20.0
                                  : Responsive.isTablet(context)
                                  ? 24.0
                                  : 32.0,
                            ),
                          ],
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: SafeArea(
        child: Builder(
          builder: (context) {
            final maxWidth = Responsive.maxContentWidth(context);
            return Container(
              width: double.infinity,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: Responsive.responsiveHorizontalPadding(context),
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: FloatingActionButton.extended(
                        onPressed: () => Get.toNamed(AppRoutes.referralInvite),
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        icon: Icon(
                          Icons.card_giftcard,
                          size: Responsive.isMobile(context)
                              ? 20.0
                              : Responsive.isTablet(context)
                              ? 24.0
                              : 28.0,
                        ),
                        label: Text(
                          'Invite Friends',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildOverviewCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
    required BuildContext context,
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
            vertical: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 18,
                          tablet: 20,
                          desktop: 22,
                        ),
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 11,
                          tablet: 12,
                          desktop: 13,
                        ),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 12.0
                    : Responsive.isTablet(context)
                    ? 16.0
                    : 20.0,
              ),
              Container(
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: Responsive.isMobile(context)
                      ? 18.0
                      : Responsive.isTablet(context)
                      ? 22.0
                      : 26.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNetworkLevel(
    BuildContext context, {
    required int level,
    required int count,
    required int points,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: Responsive.isMobile(context)
              ? 40.0
              : Responsive.isTablet(context)
              ? 48.0
              : 56.0,
          height: Responsive.isMobile(context)
              ? 40.0
              : Responsive.isTablet(context)
              ? 48.0
              : 56.0,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              level == 1 ? 'P' : (level == 2 ? 'S' : 'T'),
              style: GoogleFonts.poppins(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 12,
                  tablet: 13,
                  desktop: 14,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 14.0
              : 16.0,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                level == 1
                    ? 'Primary Referrals'
                    : (level == 2
                          ? 'Secondary Referrals'
                          : 'Tertiary Referrals'),
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Text(
                '$points points per referral',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey
                      : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Text(
          count.toString(),
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 18,
              tablet: 20,
              desktop: 22,
            ),
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionItem(
    BuildContext context,
    PointsTransactionModel transaction,
  ) {
    Color color = Colors.green;
    IconData icon = Icons.add;

    switch (transaction.type) {
      case 'level1_bonus':
        color = Colors.green;
        icon = Icons.person_add;
        break;
      case 'level2_bonus':
        color = Colors.orange;
        icon = Icons.people;
        break;
      case 'level3_bonus':
        color = Colors.blue;
        icon = Icons.groups;
        break;
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(
              Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: color,
              size: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 14.0
                : 16.0,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.typeDisplayName,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  transaction.description,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey
                        : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '+${transaction.points}',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferralItem(ReferralModel referral, BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(
              Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.person_add,
              color: Colors.green,
              size: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 14.0
                : 16.0,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  referral.level == 1
                      ? 'Primary Referral'
                      : (referral.level == 2
                            ? 'Secondary Referral'
                            : 'Tertiary Referral'),
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Code: ${referral.inviteCode}',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '+${referral.pointsAwarded}',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  void _showAllTransactions(
    BuildContext context,
    ReferralController controller,
  ) {
    // Load more transactions
    controller.loadPointsTransactions();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Container(
              padding: Responsive.responsivePadding(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'All Transactions',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 22,
                        tablet: 24,
                        desktop: 26,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      size: Responsive.isMobile(context)
                          ? 24.0
                          : Responsive.isTablet(context)
                          ? 28.0
                          : 32.0,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Obx(
                () => ListView.separated(
                  controller: scrollController,
                  padding: Responsive.responsiveHorizontalPadding(context),
                  itemCount: controller.transactions.length,
                  separatorBuilder: (context, index) => const Divider(),
                  itemBuilder: (context, index) {
                    final transaction = controller.transactions[index];
                    return _buildTransactionItem(context, transaction);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonLoader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Overview Cards Row 1
        Row(
          children: [
            Expanded(child: _buildSkeletonOverviewCard(context)),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            Expanded(child: _buildSkeletonOverviewCard(context)),
          ],
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
        ),
        // Overview Cards Row 2
        Row(
          children: [
            Expanded(child: _buildSkeletonOverviewCard(context)),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            Expanded(child: _buildSkeletonOverviewCard(context)),
          ],
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 24.0
              : 32.0,
        ),
        // Network Breakdown Skeleton
        _buildSkeletonSection(context, 200),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 24.0
              : 32.0,
        ),
        // Recent Transactions Skeleton
        _buildSkeletonSection(context, 250),
      ],
    );
  }

  Widget _buildSkeletonOverviewCard(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.all(
          Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildShimmerBlock(
                    context,
                    width: 60,
                    height: 24,
                    borderRadius: 4,
                  ),
                  const SizedBox(height: 8),
                  _buildShimmerBlock(
                    context,
                    width: 80,
                    height: 14,
                    borderRadius: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _buildShimmerBlock(context, width: 40, height: 40, borderRadius: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonSection(BuildContext context, double height) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        height: height,
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildShimmerBlock(
              context,
              width: 150,
              height: 24,
              borderRadius: 4,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSkeletonRow(context),
                  _buildSkeletonRow(context),
                  _buildSkeletonRow(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonRow(BuildContext context) {
    return Row(
      children: [
        _buildShimmerBlock(context, width: 40, height: 40, borderRadius: 8),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildShimmerBlock(
                context,
                width: 120,
                height: 16,
                borderRadius: 4,
              ),
              const SizedBox(height: 8),
              _buildShimmerBlock(
                context,
                width: 80,
                height: 12,
                borderRadius: 4,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerBlock(
    BuildContext context, {
    required double width,
    required double height,
    required double borderRadius,
  }) {
    return Shimmer.fromColors(
      baseColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]!
          : Colors.grey[300]!,
      highlightColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[700]!
          : Colors.grey[100]!,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}
