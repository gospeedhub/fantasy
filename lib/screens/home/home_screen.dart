import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../controllers/points_controller.dart';
import '../../controllers/referral_controller.dart';
import 'package:flutter/services.dart';
import '../../services/smart_invite_service.dart';
import '../premier_league/premier_league_teams_screen.dart';
import '../league/epl_team_selection_screen.dart';
import '../../controllers/team_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _hasTeam = false;
  bool _isLoadingTeam = true;

  @override
  void initState() {
    super.initState();
    _checkIfUserHasTeam();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh team status when returning to this screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkIfUserHasTeam();
    });
  }

  Future<void> _checkIfUserHasTeam() async {
    try {
      final teamController = Get.find<TeamController>();
      final hasTeam = await teamController.loadGeneralFantasyTeam();
      setState(() {
        _hasTeam = hasTeam;
        _isLoadingTeam = false;
      });
    } catch (e) {
      print('❌ HomeScreen: Error checking team status: $e');
      setState(() {
        _hasTeam = false;
        _isLoadingTeam = false;
      });
    }
  }

  // Method to refresh team status (can be called when returning from other screens)
  Future<void> refreshTeamStatus() async {
    await _checkIfUserHasTeam();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final AuthService authService = Get.find<AuthService>();

    // Get PointsController (already initialized in main.dart)

    PointsController? points;
    try {
      points = Get.find<PointsController>();
    } catch (e) {
      print('PointsController not found, attempting to initialize: $e');
      // Try to put the controller if it's not found
      try {
        points = Get.put(PointsController(), permanent: true);
        print('PointsController initialized successfully');
      } catch (e2) {
        print('Failed to initialize PointsController: $e2');
        // Create a temporary instance for this screen
        
      }
    }
    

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
                backgroundImage: user?.photoURL != null
                    ? NetworkImage(user!.photoURL!)
                    : null,
                child: user?.photoURL == null
                    ? const Icon(Icons.person, color: Colors.black87)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Hi, ${user?.displayName ?? 'Manager'}!',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              // Invite Code Card

              Builder(
                builder: (context) {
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
                  
                                     return Obx(() {
                     final stats = referralController!.stats.value;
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
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Share this code with friends to earn points',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: AppTheme.textSecondary),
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
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: accent,
                                      letterSpacing: 2,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: inviteCode),
                                );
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
                          onPressed: () async {
                            if (inviteCode != 'Loading...') {
                              try {
                                // Use the smart invite service for intelligent sharing
                                final smartInviteService =
                                    Get.find<SmartInviteService>();
                                final authService = Get.find<AuthService>();
                                final currentUser = authService.currentUser;

                                if (currentUser != null) {
                                  await smartInviteService.shareSmartInviteLink(
                                    referrerId: currentUser.uid,
                                    inviteCode: inviteCode,
                                    customMessage: 'Join me on Fantasy League!',
                                  );
                                } else {
                                  // User not available, show error
                                  Get.snackbar(
                                    'Error',
                                    'User not available for sharing',
                                  );
                                  print(
                                    'Error: User not available for sharing invite code',
                                  );
                                }
                              } catch (e) {
                                print('Error using smart invite service: $e');
                                Get.snackbar(
                                  'Error',
                                  'Failed to share invite code: $e',
                                );
                              }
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
                   });
                 },
               ),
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
                  gradient: LinearGradient(
                    colors: [accent, accent.withOpacity(0.7)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: accent.withOpacity(0.2), blurRadius: 12),
                  ],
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
                                                     Builder(
                             builder: (context) {
                               if (referralController != null) {
                                 return Obx(() {
                                   final stats = referralController!.stats.value;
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
                                 });
                               } else {
                                 // Fallback to points controller
                                 return Obx(() {
                                   return Text(
                                     points?.totalPoints.value.toString() ?? '0',
                                     style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                       color: Colors.black, 
                                       fontWeight: FontWeight.bold
                                     ),
                                   );
                                 });
                               }
                             },
                           ),
                          const SizedBox(height: 4),
                          Builder(
                            builder: (context) {
                              if (referralController != null) {
                                return Obx(() {
                                  final stats = referralController!.stats.value;
                                  if (stats != null) {
                                    // Show points breakdown
                                    final teamDraftingPoints = stats.hasReceivedTeamDraftingPoints == true ? 50 : 0;
                                    final referralPoints = stats.totalPoints - teamDraftingPoints;
                                    
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (teamDraftingPoints > 0)
                                          Text(
                                            'Team Drafting: +$teamDraftingPoints',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Colors.black54,
                                            ),
                                          ),
                                        if (referralPoints > 0)
                                          Text(
                                            'Referrals: +$referralPoints',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Colors.black54,
                                            ),
                                          ),
                                        if (teamDraftingPoints == 0 && referralPoints == 0)
                                          Text(
                                            'Tap to view details',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Colors.black54,
                                            ),
                                          ),
                                      ],
                                    );
                                  }
                                  return Text(
                                    'Loading...',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Colors.black54,
                                    ),
                                  );
                                });
                              }
                              return Text(
                                'Tap to view details',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.black54,
                                ),
                              );
                            },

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
                Text(
                  'Upcoming Fixtures',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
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
                      Text(
                        'Team A vs Team B',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 18, color: accent),
                          const SizedBox(width: 8),
                          Text(
                            'Tomorrow, 3:00 PM',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.location_on, size: 18, color: accent),
                          const SizedBox(width: 8),
                          Text(
                            'Stadium A',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Premier League Section
            Text(
              'Premier League',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.emoji_events,
                    title: 'Teams',
                    subtitle: 'View all teams',
                    onTap: () => Get.to(() => const PremierLeagueTeamsScreen()),
                    color: Colors.purple,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.table_chart,
                    title: 'League Table',
                    subtitle: 'View standings',
                    onTap: () => Get.snackbar(
                      'Coming Soon',
                      'League table  coming soon!',
                      snackPosition: SnackPosition.BOTTOM,
                      backgroundColor: Colors.blue,
                      colorText: Colors.white,
                    ),
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Quick Actions
            Text(
              'Quick Actions',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.analytics,
                    title: 'Player stats',
                    subtitle: 'View player stats and scores',
                    onTap: () => Get.toNamed('/scoring/players'),
                    color: Colors.indigo,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.sports_soccer,
                    title: 'Predictions',
                    subtitle: 'Make match predictions',
                    onTap: () {
                      Get.snackbar('info', 'predictions comming soon');
                    },
                    color: Colors.teal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _isLoadingTeam
                      ? _buildLoadingCard(context)
                      : _buildQuickActionCard(
                          context,
                          icon: _hasTeam ? Icons.settings : Icons.edit,
                          title: _hasTeam ? 'Manage Your Team' : 'Draft Team',
                          subtitle: _hasTeam 
                              ? 'View and manage your fantasy team'
                              : 'Choose EPL team and draft players',
                          onTap: () {
                            if (_hasTeam) {
                              Get.toNamed('/team-management');
                            } else {
                              Get.to(() => const EPLTeamSelectionScreen());
                            }
                          },
                          color: _hasTeam ? Colors.green : Colors.purple,
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildQuickActionCard(
                    context,
                    icon: Icons.emoji_events,
                    title: 'Season Winner',
                    subtitle: 'Predict season winner',
                    onTap: () {
                      Get.snackbar('Info', 'Season prediction comming soon');
                    },
                    color: Colors.amber,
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

  Widget _buildLoadingCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        children: [
          const CircularProgressIndicator(strokeWidth: 2),
          const SizedBox(height: 8),
          Text(
            'Loading...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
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
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color.withOpacity(0.7)),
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
              // Show immediate feedback
              Get.snackbar(
                'Logging out...',
                'you are signed out',
                duration: const Duration(seconds: 1),
                snackPosition: SnackPosition.TOP,
              );
              authService.signOut();
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
