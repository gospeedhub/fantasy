import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../routes/app_router.dart';
import '../../controllers/points_controller.dart';
import '../../controllers/app_state_controller.dart';
import '../../controllers/referral_controller.dart';
import 'package:flutter/services.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final AuthService authService = Get.find<AuthService>();
    
    // Get PointsController (already initialized in main.dart)
    final PointsController points = Get.find<PointsController>();
    
    // Get ReferralController for invite code and points
    ReferralController? referralController;
    try {
      referralController = Get.find<ReferralController>();
      // Ensure referral data is loaded
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (referralController != null) {
          referralController.loadReferralStats();
        }
      });
    } catch (e) {
      print('ReferralController not available: $e');
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Obx(() {
          final user = authService.currentUser;
          return Row(
            children: [
              CircleAvatar(
                backgroundColor: accent.withOpacity(0.2),
                backgroundImage: user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                child: user?.photoURL == null ? const Icon(Icons.person, color: Colors.black87) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Hi, ${user?.displayName ?? 'Manager'}!',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        }),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'logout') {
                _showLogoutDialog(context, authService);
              } else if (value == 'profile') {
                Get.toNamed('/profile');
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person),
                    SizedBox(width: 8),
                    Text('Profile'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await authService.refreshCurrentUser();
          // Also refresh referral data
          if (referralController != null) {
            await referralController.refreshAllData();
          }
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Invite Code Section
            if (referralController != null) ...[
              Text(
                'Share your invite code with friends',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              // Invite Code Card
              Obx(() {
                if (referralController == null) {
                  return Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withOpacity(0.3)),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: const Center(
                      child: Text('Referral system not available'),
                    ),
                  );
                }
                
                final stats = referralController.stats.value;
                final inviteCode = stats?.inviteCode ?? 'Loading...';
                
                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withOpacity(0.3)),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.card_giftcard,
                              color: accent,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your Invite Code',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Share this code with friends to earn points',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: accent.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                inviteCode,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: accent,
                                  letterSpacing: 2,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: inviteCode));
                                Get.snackbar(
                                  'Copied!',
                                  'Invite code copied to clipboard',
                                  duration: const Duration(seconds: 2),
                                );
                              },
                              icon: Icon(Icons.copy, color: accent),
                              tooltip: 'Copy invite code',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (inviteCode != 'Loading...') {
                              // App store URLs - Update these with your actual app store URLs
                              const String androidPlayStoreUrl = 'https://play.google.com/store/apps/details?id=com.fantasy.league';
                              const String iosAppStoreUrl = 'https://apps.apple.com/app/fantasy-league/id1234567890';
                              
                              final shareMessage = 'Join me on Fantasy League!\n\n'
                                  'Invite Code: $inviteCode\n\n'
                                  'Download the app:\n'
                                  'Android: $androidPlayStoreUrl\n'
                                  'iOS: $iosAppStoreUrl\n\n'
                                  'Enter this code when signing up to get bonus points!';
                              
                              Share.share(
                                shareMessage,
                                subject: 'Join Fantasy League with my invite code!',
                              );
                            }
                          },
                          icon: const Icon(Icons.share, size: 20),
                          label: const Text('Share Invite Code'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 24),
            ],
            
            // Points Card - Updated to use referral system points
            GestureDetector(
              onTap: () {
                if (referralController != null) {
                  Get.toNamed('/referral/stats');
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [accent, accent.withOpacity(0.7)]),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: accent.withOpacity(0.2), blurRadius: 12)],
                ),
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    Icon(Icons.sports_soccer, size: 48, color: Colors.black),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Your Points', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.black)),
                          Obx(() {
                            if (referralController != null) {
                              final stats = referralController.stats.value;
                              if (stats == null) {
                                return Text(
                                  'Loading...',
                                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                    color: Colors.black, 
                                    fontWeight: FontWeight.bold
                                  ),
                                );
                              }
                              // Use referral system points
                              return Text(
                                referralController.formattedTotalPoints,
                                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                  color: Colors.black, 
                                  fontWeight: FontWeight.bold
                                ),
                              );
                            } else {
                              // Fallback to points controller
                              return Text(
                                points.totalPoints.value.toString(),
                                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                  color: Colors.black, 
                                  fontWeight: FontWeight.bold
                                ),
                              );
                            }
                          }),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to view details',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios, color: Colors.white),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Fixtures Carousel
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Upcoming Fixtures', style: Theme.of(context).textTheme.titleLarge),
                TextButton(onPressed: () {}, child: const Text('See All')),
              ],
            ),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (ctx, i) => Container(
                  width: 200,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withOpacity(0.2)),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Team A vs Team B', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 18, color: accent),
                          const SizedBox(width: 8),
                          Text('Tomorrow, 3:00 PM', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.location_on, size: 18, color: accent),
                          const SizedBox(width: 8),
                          Text('Stadium A', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Quick Actions
            Text('Quick Actions', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.card_giftcard,
                    title: 'Referrals',
                    subtitle: 'Earn points',
                    onTap: () => Get.toNamed('/referral/stats'),
                    color: accent,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.sports_soccer,
                    title: 'Build Team',
                    subtitle: 'Create fantasy team',
                    onTap: () => Get.toNamed('/fantasy-team-builder'),
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.leaderboard,
                    title: 'League',
                    subtitle: 'Join competitions',
                    onTap: () => Get.toNamed('/league-onboarding'),
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.person,
                    title: 'Profile',
                    subtitle: 'Manage account',
                    onTap: () => Get.toNamed('/profile'),
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: const MainBottomNav(currentIndex: 0),
    );
  }

  Widget _buildQuickActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              authService.signOut();
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
