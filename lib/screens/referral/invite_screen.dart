import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../theme/theme.dart';
import '../../services/smart_invite_service.dart';
import '../../utils/responsive.dart';
import '../../routes/app_router.dart';

class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final GlobalKey _qrKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    ReferralController referralController;
    try {
      referralController = Get.find<ReferralController>();
    } catch (e) {
      print('ReferralController not available: $e');
      return Scaffold(
        appBar: const MainAppBar(
          title: 'Invite Friends',
          showSearch: false,
          showBackWhenNoStack: true,
          fallbackBackRoute: AppRoutes.referralStats,
        ),
        body: const Center(child: Text('Referral system not available')),
      );
    }

    return Scaffold(
      appBar: const MainAppBar(
        title: 'Invite Friends',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.referralStats,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await referralController.loadReferralStats();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Section
                    Container(
                      height: Responsive.isMobile(context)
                          ? 170.0
                          : Responsive.isTablet(context)
                          ? 220.0
                          : 240.0,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        image: const DecorationImage(
                          image: AssetImage(
                            'lib/assets/images/Onscreen/reward.jpg',
                          ),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.black.withOpacity(
                            0.4,
                          ), // Dark overlay for text readability
                        ),
                        child: Stack(
                          children: [
                            // Background SVG Icon (Back)
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: SvgPicture.asset(
                                'lib/assets/svgs/referrals.svg',
                                width: 60,
                                height: 60,
                                colorFilter: const ColorFilter.mode(
                                  Colors.white,
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),
                            // Content
                            Padding(
                              padding: Responsive.responsivePadding(context),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Top section with icon and text
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Front SVG Icon
                                      SvgPicture.asset(
                                        'lib/assets/svgs/referrals.svg',
                                        width: Responsive.isMobile(context)
                                            ? 24.0
                                            : Responsive.isTablet(context)
                                            ? 28.0
                                            : 32.0,
                                        height: Responsive.isMobile(context)
                                            ? 24.0
                                            : Responsive.isTablet(context)
                                            ? 28.0
                                            : 32.0,
                                        colorFilter: const ColorFilter.mode(
                                          Colors.white,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                      SizedBox(
                                        height: Responsive.isMobile(context)
                                            ? 8.0
                                            : Responsive.isTablet(context)
                                            ? 10.0
                                            : 12.0,
                                      ),
                                      Text(
                                        'Earn Rewards by Inviting Friends!',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 16,
                                                tablet: 18,
                                                desktop: 20,
                                              ),
                                        ),
                                      ),
                                      SizedBox(
                                        height: Responsive.isMobile(context)
                                            ? 6.0
                                            : Responsive.isTablet(context)
                                            ? 8.0
                                            : 10.0,
                                      ),
                                      Text(
                                        'Get 5 points for each friend you invite, plus bonus points when they invite others!',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white.withOpacity(0.9),
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 13,
                                                tablet: 14,
                                                desktop: 15,
                                              ),
                                          fontWeight: FontWeight.w400,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                  // Call to action at bottom
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: Responsive.isMobile(context)
                                          ? 10.0
                                          : Responsive.isTablet(context)
                                          ? 12.0
                                          : 16.0,
                                      vertical: Responsive.isMobile(context)
                                          ? 5.0
                                          : Responsive.isTablet(context)
                                          ? 6.0
                                          : 8.0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.stars,
                                          color: Colors.white,
                                          size: Responsive.isMobile(context)
                                              ? 14.0
                                              : Responsive.isTablet(context)
                                              ? 16.0
                                              : 18.0,
                                        ),
                                        SizedBox(
                                          width: Responsive.isMobile(context)
                                              ? 4.0
                                              : Responsive.isTablet(context)
                                              ? 6.0
                                              : 8.0,
                                        ),
                                        Text(
                                          'Start Earning Now',
                                          style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            fontSize:
                                                Responsive.responsiveFontSize(
                                                  context,
                                                  mobile: 11,
                                                  tablet: 12,
                                                  desktop: 13,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 16.0
                          : Responsive.isTablet(context)
                          ? 20.0
                          : 24.0,
                    ),

                    // Points Breakdown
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
                              'Reward Structure',
                              style: GoogleFonts.poppins(
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 18,
                                  tablet: 20,
                                  desktop: 22,
                                ),
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            SizedBox(
                              height: Responsive.isMobile(context)
                                  ? 16.0
                                  : Responsive.isTablet(context)
                                  ? 20.0
                                  : 24.0,
                            ),
                            _buildRewardRow(
                              icon: Icons.person_add,
                              title: 'Primary Referral',
                              points: '5 points',
                              color: Colors.green,
                              context: context,
                            ),
                            SizedBox(
                              height: Responsive.isMobile(context)
                                  ? 8.0
                                  : Responsive.isTablet(context)
                                  ? 10.0
                                  : 12.0,
                            ),
                            _buildRewardRow(
                              icon: Icons.people,
                              title: 'Secondary Referral',
                              points: '3 points',
                              color: Colors.orange,
                              context: context,
                            ),
                            SizedBox(
                              height: Responsive.isMobile(context)
                                  ? 8.0
                                  : Responsive.isTablet(context)
                                  ? 10.0
                                  : 12.0,
                            ),
                            _buildRewardRow(
                              icon: Icons.groups,
                              title: 'Tertiary Referral',
                              points: '1 point',
                              color: Colors.blue,
                              context: context,
                            ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 12.0
                          : Responsive.isTablet(context)
                          ? 16.0
                          : 20.0,
                    ),

                    // Invite Code Section
                    Obx(() {
                      final stats = referralController.stats.value;
                      if (stats == null) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      return Column(
                        children: [
                          // Invite Code Card
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: Responsive.responsivePadding(context),
                              child: Column(
                                children: [
                                  Text(
                                    'Your Invite Code',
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
                                        ? 12.0
                                        : Responsive.isTablet(context)
                                        ? 16.0
                                        : 20.0,
                                  ),

                                  // Code Display
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: Responsive.isMobile(context)
                                          ? 24.0
                                          : Responsive.isTablet(context)
                                          ? 32.0
                                          : 40.0,
                                      vertical: Responsive.isMobile(context)
                                          ? 10.0
                                          : Responsive.isTablet(context)
                                          ? 12.0
                                          : 16.0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.accentColor.withOpacity(
                                        0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppTheme.accentColor.withOpacity(
                                          0.3,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          stats.inviteCode ?? 'Not available',
                                          style: GoogleFonts.poppins(
                                            fontSize:
                                                Responsive.responsiveFontSize(
                                                  context,
                                                  mobile: 20,
                                                  tablet: 24,
                                                  desktop: 28,
                                                ),
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 4,
                                            color: AppTheme.accentColor,
                                          ),
                                        ),
                                        SizedBox(
                                          width: Responsive.isMobile(context)
                                              ? 16.0
                                              : Responsive.isTablet(context)
                                              ? 20.0
                                              : 24.0,
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              Get.find<SmartInviteService>()
                                                  .copyInviteCode(),
                                          icon: Icon(
                                            Icons.copy,
                                            color: AppTheme.accentColor,
                                            size: Responsive.isMobile(context)
                                                ? 24.0
                                                : Responsive.isTablet(context)
                                                ? 28.0
                                                : 32.0,
                                          ),
                                          tooltip: 'Copy code',
                                        ),
                                      ],
                                    ),
                                  ),

                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 12.0
                                        : Responsive.isTablet(context)
                                        ? 16.0
                                        : 20.0,
                                  ),

                                  // Action Buttons
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 40,
                                          child: ElevatedButton(
                                            onPressed: () =>
                                                Get.find<SmartInviteService>()
                                                    .shareInvite(),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.accentColor,
                                              foregroundColor: Colors.white,
                                              textStyle: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            child: const Text('Share Link'),
                                          ),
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
                                        child: SizedBox(
                                          height: 40,
                                          child: ElevatedButton(
                                            onPressed: () =>
                                                Get.find<SmartInviteService>()
                                                    .copyInviteLink(),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.accentColor,
                                              foregroundColor: Colors.white,
                                              textStyle: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            child: const Text('Copy Link'),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),

                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 16.0
                                : Responsive.isTablet(context)
                                ? 20.0
                                : 24.0,
                          ),

                          // QR Code Section
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: Responsive.responsivePadding(context),
                              child: Column(
                                children: [
                                  Text(
                                    'QR Code',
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
                                    RepaintBoundary(
                                      key: _qrKey,
                                      child: Container(
                                        padding: Responsive.responsivePadding(
                                          context,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                        child: (stats.inviteCode != null &&
                                                stats.inviteCode!.isNotEmpty)
                                            ? QrImageView(
                                                data: Get.find<
                                                        SmartInviteService>()
                                                    .generateQRCodeData(
                                                  stats.inviteCode!,
                                                ),
                                                version: QrVersions.auto,
                                                size: Responsive.isMobile(
                                                        context)
                                                    ? 160.0
                                                    : Responsive.isTablet(
                                                            context)
                                                    ? 200.0
                                                    : 240.0,
                                                backgroundColor: Colors.white,
                                                foregroundColor: Colors.black,
                                              )
                                            : SizedBox(
                                                width: Responsive.isMobile(
                                                        context)
                                                    ? 160.0
                                                    : Responsive.isTablet(
                                                            context)
                                                    ? 200.0
                                                    : 240.0,
                                                height: Responsive.isMobile(
                                                        context)
                                                    ? 160.0
                                                    : Responsive.isTablet(
                                                            context)
                                                    ? 200.0
                                                    : 240.0,
                                                child: const Center(
                                                  child:
                                                      CircularProgressIndicator(),
                                                ),
                                              ),
                                      ),
                                    ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 12.0
                                        : Responsive.isTablet(context)
                                        ? 16.0
                                        : 20.0,
                                  ),
                                  Text(
                                    'Let friends scan this QR code to join with your referral',
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 12,
                                        tablet: 13,
                                        desktop: 14,
                                      ),
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  SizedBox(
                                    height: Responsive.isMobile(context)
                                        ? 16.0
                                        : Responsive.isTablet(context)
                                        ? 20.0
                                        : 24.0,
                                  ),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 48,
                                    child: ElevatedButton.icon(
                                      onPressed: () =>
                                          Get.find<SmartInviteService>()
                                              .captureAndShareQRCode(_qrKey),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.accentColor,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        elevation: 0,
                                      ),
                                      icon: Icon(
                                        GetPlatform.isWeb
                                            ? Icons.copy
                                            : Icons.share,
                                        size: 20,
                                      ),
                                      label: Text(
                                        GetPlatform.isWeb
                                            ? 'Copy QR Code'
                                            : 'Share QR Code',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRewardRow({
    required IconData icon,
    required String title,
    required String points,
    required Color color,
    required BuildContext context,
  }) {
    return Row(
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
                ? 20.0
                : Responsive.isTablet(context)
                ? 24.0
                : 28.0,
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
          child: Text(
            title,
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
        ),
        Text(
          points,
          style: GoogleFonts.poppins(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
            ),
          ),
        ),
      ],
    );
  }
}
