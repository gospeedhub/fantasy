import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/referral_controller.dart';
import '../../theme/theme.dart';
import '../../widgets/custom_button.dart';
import '../../routes/app_router.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../services/smart_invite_service.dart';
import '../../services/auth_service.dart';

class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    ReferralController referralController;
    try {
      referralController = Get.find<ReferralController>();
    } catch (e) {
      print('ReferralController not available: $e');
      return Scaffold(
        appBar: AppBar(
          title: const Text('Invite Friends'),
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: const Center(child: Text('Referral system not available')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Invite Friends',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await referralController.loadReferralStats();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Section
              Container(
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  image: const DecorationImage(
                    image: AssetImage('lib/assets/images/Onscreen/reward.jpg'),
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Top section with icon and text
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Front SVG Icon
                                SvgPicture.asset(
                                  'lib/assets/svgs/referrals.svg',
                                  width: 32,
                                  height: 32,
                                  colorFilter: const ColorFilter.mode(
                                    Colors.white,
                                    BlendMode.srcIn,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Earn Rewards by Inviting Friends!',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Get 5 points for each friend you invite, plus bonus points when they invite others!',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            // Call to action at bottom
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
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
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Start Earning Now',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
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

              const SizedBox(height: 24),

              // Points Breakdown
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reward Structure',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      _buildRewardRow(
                        icon: Icons.person_add,
                        title: 'Direct Invite (Level 1)',
                        points: '5 points',
                        color: Colors.green,
                      ),
                      const SizedBox(height: 8),
                      _buildRewardRow(
                        icon: Icons.people,
                        title: 'Level 2 Referral',
                        points: '3 points',
                        color: Colors.orange,
                      ),
                      const SizedBox(height: 8),
                      _buildRewardRow(
                        icon: Icons.groups,
                        title: 'Level 3 Referral',
                        points: '1 point',
                        color: Colors.blue,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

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
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Text(
                              'Your Invite Code',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 16),

                            // Code Display
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accentColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppTheme.accentColor.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    stats.inviteCode ?? 'N/A',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 4,
                                          color: AppTheme.accentColor,
                                        ),
                                  ),
                                  const SizedBox(width: 16),
                                  IconButton(
                                    onPressed: () => _copyToClipboard(
                                      stats.inviteCode ?? '',
                                      'Invite code',
                                    ),
                                    icon: Icon(
                                      Icons.copy,
                                      color: AppTheme.accentColor,
                                    ),
                                    tooltip: 'Copy code',
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Action Buttons
                            Row(
                              children: [
                                Expanded(
                                  child: CustomButton(
                                    text: 'Share Link',
                                    onPressed: () async {
                                      try {
                                        // Use the smart invite service for intelligent sharing
                                        final smartInviteService =
                                            Get.find<SmartInviteService>();
                                        final authService =
                                            Get.find<AuthService>();
                                        final currentUser =
                                            authService.currentUser;

                                        if (currentUser != null &&
                                            stats.inviteCode != null) {
                                          await smartInviteService
                                              .shareSmartInviteLink(
                                                referrerId: currentUser.uid,
                                                inviteCode: stats.inviteCode,
                                                customMessage:
                                                    'Join me on Fantasy League!',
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
                                        print(
                                          'Error using smart invite service: $e',
                                        );
                                        Get.snackbar(
                                          'Error',
                                          'Failed to share invite link: $e',
                                        );
                                      }
                                    },
                                    backgroundColor: AppTheme.primaryColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: CustomButton(
                                    text: 'Copy Link',
                                    onPressed: () => _copyToClipboard(
                                      stats.inviteLink ?? '',
                                      'Invite link',
                                    ),
                                    backgroundColor: AppTheme.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // QR Code Section
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Text(
                              'QR Code',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: QrImageView(
                                data: stats.inviteLink ?? '',
                                version: QrVersions.auto,
                                size: 200.0,
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Let friends scan this QR code to join with your referral',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppTheme.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),

              const SizedBox(height: 24),

              // Current Stats
              Obx(() {
                final stats = referralController.stats.value;
                if (stats == null) return const SizedBox.shrink();

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Referral Stats',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatItem(
                                icon: Icons.stars,
                                label: 'Total Points',
                                value: stats.totalPoints.toString(),
                                color: Colors.amber,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildStatItem(
                                icon: Icons.people,
                                label: 'Direct Referrals',
                                value: stats.totalReferrals.toString(),
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatItem(
                                icon: Icons.account_tree,
                                label: 'Total Network',
                                value: stats.network.total.toString(),
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildStatItem(
                                icon: Icons.military_tech,
                                label: 'Your Level',
                                value: stats.levelDisplayName,
                                color: Colors.purple,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 24),

              // Generate New Code Button
              Obx(
                () => CustomButton(
                  text: 'Generate New Code',
                  onPressed: referralController.isLoading.value
                      ? null
                      : () => _showGenerateNewCodeDialog(
                          context,
                          referralController,
                        ),
                  backgroundColor: Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Get.toNamed(AppRoutes.referralStats),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.analytics),
        label: const Text('View Stats'),
      ),
      bottomNavigationBar: MainBottomNav(currentIndex: 2),
    );
  }

  Widget _buildRewardRow({
    required IconData icon,
    required String title,
    required String points,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
        Text(
          points,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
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
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    Get.snackbar(
      'Copied!',
      '$label copied to clipboard',
      duration: const Duration(seconds: 2),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void _showGenerateNewCodeDialog(
    BuildContext context,
    ReferralController controller,
  ) {
    Get.dialog(
      AlertDialog(
        title: const Text('Generate New Code?'),
        content: const Text(
          'This will deactivate your current invite code and generate a new one. Your existing referrals will not be affected.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Get.back();
              controller.generateNewInviteCode();
            },
            child: const Text('Generate'),
          ),
        ],
      ),
    );
  }
}
