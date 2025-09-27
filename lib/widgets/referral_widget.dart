import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/referral_controller.dart';
import '../theme/theme.dart';
import '../services/smart_invite_service.dart';
import '../services/auth_service.dart';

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
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('Referral system not available'),
        ),
      );
    }

    return Obx(() {
      if (referralController == null) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Text('Referral system not available'),
          ),
        );
      }

      final stats = referralController.stats.value;

      if (stats == null) {
        return const SizedBox.shrink();
      }

      return Card(
        margin: const EdgeInsets.all(12),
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
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.card_giftcard,
                        color: AppTheme.accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Referral Rewards',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Get.toNamed('/referral/stats'),
                      icon: const Icon(Icons.arrow_forward_ios, size: 16),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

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
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildQuickStat(
                        context,
                        icon: Icons.people,
                        label: 'Referrals',
                        value: stats.totalReferrals.toString(),
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 16),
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

                const SizedBox(height: 16),
                // Invite Code Display
                if (stats.inviteCode != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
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
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          stats.inviteCode!,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: AppTheme.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => Get.toNamed('/referral/invite'),

                        label: Text(
                          'Invite Friends',
                          style: GoogleFonts.poppins(),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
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
                            Get.snackbar(
                              'Error',
                              'User or invite code not available',
                            );
                            print(
                              'Error: User or invite code not available for sharing',
                            );
                          }
                        } catch (e) {
                          print('Error using smart invite service: $e');
                          Get.snackbar(
                            'Error',
                            'Failed to share invite link: $e',
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Icon(Icons.share, size: 16),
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
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey
                : AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
