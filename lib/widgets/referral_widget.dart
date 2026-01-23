import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/referral_controller.dart';
import '../theme/theme.dart';
import '../services/smart_invite_service.dart';
import '../services/auth_service.dart';
import '../services/toast_service.dart';
import '../utils/responsive.dart';

class ReferralWidget extends StatelessWidget {
  const ReferralWidget({super.key});

  @override
  Widget build(BuildContext context) {
    ReferralController? referralController;
    try {
      referralController = Get.find<ReferralController>();
    } catch (e) {
      print('ReferralController not available: $e');
      // Return a placeholder widget if controller is not available
      return Card(
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Text(
            'Referral system not available',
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
      );
    }

    return Obx(() {
      if (referralController == null) {
        return Card(
          child: Padding(
            padding: Responsive.responsivePadding(context),
            child: Text(
              'Referral system not available',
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
        );
      }

      final stats = referralController.stats.value;

      if (stats == null) {
        return const SizedBox.shrink();
      }

      return Card(
        margin: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 20.0
              : 24.0,
          vertical: Responsive.isMobile(context)
              ? 4.0
              : Responsive.isTablet(context)
              ? 8.0
              : 12.0,
        ),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor.withOpacity(0.1),
                AppTheme.accentColor.withOpacity(0.1),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(
                        Responsive.isMobile(context)
                            ? 4.0
                            : Responsive.isTablet(context)
                            ? 6.0
                            : 8.0,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.card_giftcard,
                        color: AppTheme.accentColor,
                        size: Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 18.0
                            : 20.0,
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 12.0
                          : 16.0,
                    ),
                    Text(
                      'Referral Rewards',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 15,
                          tablet: 17,
                          desktop: 19,
                        ),
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Get.toNamed('/referral/stats'),
                      icon: Icon(
                        Icons.arrow_forward_ios,
                        size: Responsive.isMobile(context)
                            ? 14.0
                            : Responsive.isTablet(context)
                            ? 16.0
                            : 18.0,
                      ),
                    ),
                  ],
                ),

                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 4.0
                      : Responsive.isTablet(context)
                      ? 8.0
                      : 12.0,
                ),

                // Quick Stats
                Row(
                  children: [
                    Expanded(
                      child: _buildQuickStat(
                        context,
                        icon: Icons.stars,
                        label: 'Points',
                        value: referralController.formattedTotalPoints,
                        color: Colors.amber,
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
                      child: _buildQuickStat(
                        context,
                        icon: Icons.people,
                        label: 'Referrals',
                        value: stats.totalReferrals.toString(),
                        color: Colors.green,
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
                      child: _buildQuickStat(
                        context,
                        icon: Icons.account_tree,
                        label: 'Network',
                        value: stats.network.total.toString(),
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),

                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 4.0
                      : Responsive.isTablet(context)
                      ? 8.0
                      : 12.0,
                ),
                // Invite Code Display
                if (stats.inviteCode != null) ...[
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 2.0
                        : Responsive.isTablet(context)
                        ? 4.0
                        : 6.0,
                  ),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.isMobile(context)
                          ? 12.0
                          : Responsive.isTablet(context)
                          ? 16.0
                          : 20.0,
                      vertical: Responsive.isMobile(context)
                          ? 6.0
                          : Responsive.isTablet(context)
                          ? 8.0
                          : 10.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Your Code: ',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 11,
                              tablet: 12,
                              desktop: 13,
                            ),
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          stats.inviteCode!,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 13,
                              tablet: 14,
                              desktop: 15,
                            ),
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: AppTheme.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 4.0
                      : Responsive.isTablet(context)
                      ? 8.0
                      : 12.0,
                ),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => Get.toNamed('/referral/invite'),

                        label: Text(
                          'Invite Friends',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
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
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 12.0
                          : 16.0,
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        try {
                          // Use the smart invite service for intelligent sharing
                          final smartInviteService =
                              Get.find<SmartInviteService>();
                          final authService = Get.find<AuthService>();
                          final currentUser = authService.currentUser;

                          if (currentUser != null && stats.inviteCode != null) {
                            await smartInviteService.shareSmartInviteLink(
                              referrerId: currentUser.uid,
                              inviteCode: stats.inviteCode,
                              customMessage: 'Join me on Fantasy League!',
                            );
                          } else {
                            // User or invite code not available, show error
                            ToastService.showError(
                              'User or invite code not available.',
                            );
                            print(
                              'Error: User or invite code not available for sharing',
                            );
                          }
                        } catch (e) {
                          print('Error using smart invite service: $e');
                          ToastService.showError(
                            'Failed to share invite link. Please try again.',
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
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
                      ),
                      child: Icon(
                        Icons.share,
                        size: Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 18.0
                            : 20.0,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildQuickStat(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 20.0
              : 24.0,
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 2.0
              : Responsive.isTablet(context)
              ? 4.0
              : 6.0,
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 13,
              tablet: 15,
              desktop: 17,
            ),
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 9,
              tablet: 10,
              desktop: 11,
            ),
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey
                : AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
