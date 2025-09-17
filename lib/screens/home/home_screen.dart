import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../controllers/points_controller.dart';
import '../../controllers/referral_controller.dart';
import '../../controllers/fixtures_controller.dart';
import '../../controllers/drafting_points_controller.dart';
import '../../services/smart_invite_service.dart';
import '../premier_league/premier_league_teams_screen.dart';
import '../league/epl_team_selection_screen.dart';
import '../fantasy_team/team_builder_screen.dart';
import '../admin/weekly_endpoints_screen.dart';
import '../../controllers/team_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late TeamController _teamController;
  late CarouselSliderController _carouselController;
  Timer? _timer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();

    // Initialize CarouselController
    _carouselController = CarouselSliderController();

    // Start auto-sliding
    _startAutoSlide();

    // Get team controller
    _teamController = Get.find<TeamController>();

    // Initialize team state on first load
    _initializeTeamState();

    // Initialize fixtures controller immediately
    if (!Get.isRegistered<FixturesController>()) {
      Get.put(FixturesController(), permanent: true);
    }

    // Ensure controllers are initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _safeFind<ReferralController>()?.loadReferralStats();
      _safeFind<DraftingPointsController>()?.loadDraftingPointsStatus();
    });
  }

  void _startAutoSlide() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (mounted) {
        try {
          _currentPage = (_currentPage + 1) % 3;
          _carouselController.nextPage(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
        } catch (e) {
          debugPrint('[WARNING] HomeScreen: CarouselSlider not ready - $e');
        }
      }
    });
  }

  void _stopAutoSlide() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopAutoSlide();
    super.dispose();
  }

  // Helper to avoid try/catch noise
  T? _safeFind<T>() {
    try {
      return Get.find<T>();
    } catch (_) {
      return null;
    }
  }

  // Helper to safely get or create FixturesController
  FixturesController _getFixturesController() {
    try {
      return Get.find<FixturesController>();
    } catch (e) {
      return Get.put(FixturesController(), permanent: true);
    }
  }

  Future<void> _initializeTeamState() async {
    try {
      // Load team state once on initialization
      await _teamController.loadGeneralFantasyTeam();

      // Initialize draft team state
      await _teamController.initializeDraftTeam();

      debugPrint('[SUCCESS] HomeScreen: Team and draft state initialized');
    } catch (e) {
      debugPrint('[ERROR] HomeScreen: Error initializing team state: $e');
    }
  }

  Future<void> _refreshAll() async {
    final auth = Get.find<AuthService>();
    await auth.refreshCurrentUser();
    await _safeFind<ReferralController>()?.refreshAllData();

    // Refresh both team and draft states
    await _teamController.loadGeneralFantasyTeam();
    await _teamController.initializeDraftTeam();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final authService = Get.find<AuthService>();

    // Ensure PointsController exists (fallback)
    PointsController? pointsCtrl = _safeFind<PointsController>();
    pointsCtrl ??= Get.put(PointsController(), permanent: true);

    // Referral controller
    final referralController = _safeFind<ReferralController>();

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        // titleSpacing: 0,
        title: Row(
          children: [
            Obx(() {
              final user = authService.currentUser;
              return CircleAvatar(
                radius: 18,
                backgroundColor: accent.withOpacity(0.2),
                backgroundImage: user?.photoURL != null
                    ? NetworkImage(user!.photoURL!)
                    : null,
                child: user?.photoURL == null
                    ? const Icon(Icons.person, color: Colors.white)
                    : null,
              );
            }),
            const SizedBox(width: 12),
            Expanded(
              child: Obx(() {
                final user = authService.currentUser;
                final name = user?.displayName?.trim().isNotEmpty == true
                    ? user!.displayName!
                    : 'Manager';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome!',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$name',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (value) {
              if (value == 'logout') {
                _showLogoutDialog(context, authService);
              } else if (value == 'profile') {
                Get.toNamed('/profile');
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person),
                    SizedBox(width: 8),
                    Text('Profile'),
                  ],
                ),
              ),
              PopupMenuItem(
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
        onRefresh: _refreshAll,
        child: Obx(() {
          final hasTeam = _teamController.hasTeam.value;

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              // ============== TOP: Dynamic Welcome Section ==============
              _buildDynamicWelcomeSection(context, hasTeam),
              const SizedBox(height: 20),

              // ============== Points + Invite Section ==============
              _buildPointsInviteSection(
                context,
                referralController,
                pointsCtrl!,
              ),
              const SizedBox(height: 20),

              // ============== Your Team ==============
              _buildYourTeamCard(context, hasTeam),

              const SizedBox(height: 20),

              // ============== Premier League ==============
              _buildLeagueRow(context),

              const SizedBox(height: 20),

              // ============== Upcoming Fixtures (placeholder demo) ==============
              _buildFixtures(context),

              const SizedBox(height: 20),

              // ============== Quick Actions (responsive wrap) ==============
              _buildQuickActions(context),
            ],
          );
        }),
      ),
    );
  }

  // -------------------------------------------------------------
  // DYNAMIC WELCOME SECTION WITH SLIDESHOW
  // -------------------------------------------------------------
  Widget _buildDynamicWelcomeSection(BuildContext context, bool hasTeam) {
    return Column(
      children: [
        CarouselSlider(
          carouselController: _carouselController,
          options: CarouselOptions(
            height: 160, // Card height

            autoPlay: false, // We'll handle auto-play manually
            enlargeCenterPage: true, // Make center card bigger
            viewportFraction: 1, // Show part of side cards with better spacing
            enableInfiniteScroll: true,
            padEnds: true, // Add padding at ends to prevent overflow
            onPageChanged: (index, reason) {
              setState(() {
                _currentPage = index;
              });
              // Restart auto-slide after manual swipe
              _stopAutoSlide();
              _startAutoSlide();
            },
          ),
          items: [
            _buildWelcomeCard(context, hasTeam, 0),
            _buildWelcomeCard(context, hasTeam, 1),
            _buildWelcomeCard(context, hasTeam, 2),
          ],
        ),
        const SizedBox(height: 16),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _currentPage == index
                    ? AppTheme.primaryColor
                    : AppTheme.primaryColor.withOpacity(0.3),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildWelcomeCard(BuildContext context, bool hasTeam, int index) {
    final cards = [
      _buildSeasonCard(context),
      _buildTeamsCard(context),
      _buildMatchesCard(context),
    ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GestureDetector(
          onTap: () => _handleWelcomeCardTap(context, index),
          onPanDown: (_) => _stopAutoSlide(),
          onPanEnd: (_) => _startAutoSlide(),
          child: cards[index],
        ),
      ),
    );
  }

  void _handleWelcomeCardTap(BuildContext context, int index) {
    switch (index) {
      case 0: // Season card
        Get.toNamed('/leaderboards');
        break;
      case 1: // Teams card
        Get.to(() => const PremierLeagueTeamsScreen());
        break;
      case 2: // Matches card
        _showAllFixtures(context);
        break;
    }
  }

  Widget _buildSeasonCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: const DecorationImage(
          image: AssetImage('lib/assets/images/Onscreen/premmier.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          // Dark overlay for better text visibility
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.3),
                  Colors.black.withOpacity(0.6),
                ],
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Logo and Title Row
                Row(
                  children: [
                    SvgPicture.asset(
                      'lib/assets/svgs/premierlogo.svg',
                      width: 32,
                      height: 32,
                      colorFilter: const ColorFilter.mode(
                        Colors.white,
                        BlendMode.srcIn,
                      ),
                      placeholderBuilder: (context) => const Icon(
                        Icons.sports_soccer,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'PREMIER LEAGUE',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                // Subtitle
                Text(
                  'SEASON 2025/26',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                // Action Button aligned to the right
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _handleWelcomeCardTap(context, 0),
                      icon: const Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFFD700), // Gold color for visibility
                        size: 14,
                      ),
                      label: Text(
                        'STANDINGS',
                        style: GoogleFonts.poppins(
                          color: const Color(
                            0xFFFFD700,
                          ), // Gold color for visibility
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        backgroundColor: Colors.white.withOpacity(0.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: const DecorationImage(
          image: AssetImage('lib/assets/images/Onscreen/teams.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          // Dark overlay for better text visibility
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.3),
                  Colors.black.withOpacity(0.6),
                ],
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon and Title Row
                Row(
                  children: [
                    const Icon(Icons.groups, color: Colors.white, size: 32),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '20 TEAMS',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                // Subtitle
                Text(
                  'COMPETING FOR GLORY',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                // Action Button aligned to the right
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _handleWelcomeCardTap(context, 1),
                      icon: const Icon(
                        Icons.arrow_forward,
                        color: Color(0xFF00FF88), // Bright green for visibility
                        size: 14,
                      ),
                      label: Text(
                        'VIEW TEAMS',
                        style: GoogleFonts.poppins(
                          color: const Color(
                            0xFF00FF88,
                          ), // Bright green for visibility
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        backgroundColor: Colors.white.withOpacity(0.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchesCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: const DecorationImage(
          image: AssetImage('lib/assets/images/Onscreen/matches.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          // Dark overlay for better text visibility
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.3),
                  Colors.black.withOpacity(0.6),
                ],
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon and Title Row
                Row(
                  children: [
                    const Icon(
                      Icons.sports_soccer,
                      color: Colors.white,
                      size: 32,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '380 MATCHES',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                // Subtitle
                Text(
                  'THRILLING SEASON AHEAD',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                // Action Button aligned to the right
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _handleWelcomeCardTap(context, 2),
                      icon: const Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFF6B35), // Orange color for visibility
                        size: 14,
                      ),
                      label: Text(
                        'VIEW FIXTURES',
                        style: GoogleFonts.poppins(
                          color: const Color(
                            0xFFFF6B35,
                          ), // Orange color for visibility
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        backgroundColor: Colors.white.withOpacity(0.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // POINTS + INVITE SECTION
  // -------------------------------------------------------------
  Widget _buildPointsInviteSection(
    BuildContext context,
    ReferralController? referralController,
    PointsController pointsCtrl,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor,
            AppTheme.primaryColor.withOpacity(0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Points Section
          Expanded(
            child: GestureDetector(
              onTap: () => Get.toNamed('/points-analysis'),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.sports_soccer,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your Points',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      _buildPointsValue(referralController, pointsCtrl),
                    ],
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white70,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          // Invite Button
          if (referralController != null)
            Obx(() {
              final stats = referralController.stats.value;
              final inviteCode = (stats?.inviteCode ?? '').trim().isNotEmpty
                  ? stats!.inviteCode
                  : null;

              return ElevatedButton.icon(
                onPressed: inviteCode == null
                    ? null
                    : () => _showInviteOptions(context, inviteCode),
                icon: const Icon(Icons.share, size: 16),
                label: const Text('Invite', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.primaryColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPointsValue(
    ReferralController? referralController,
    PointsController pointsCtrl,
  ) {
    return Obx(() {
      final draftingController = _safeFind<DraftingPointsController>();
      
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Referral Points (existing)
          if (referralController != null) ...[
            Builder(
              builder: (context) {
                final stats = referralController.stats.value;
                if (stats == null) {
                  return const Text(
                    'Loading...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                }
                return Text(
                  referralController.formattedTotalPoints,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                );
              },
            ),
          ] else ...[
            Builder(
              builder: (context) {
                final total = pointsCtrl.totalPoints.value;
                return Text(
                  '$total',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 4),
          // Total Points Display (simplified)
          if (draftingController != null) ...[
            Text(
              '${draftingController.totalPoints.value} total points',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ] else ...[
            const Text(
              'Loading points...',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      );
    });
  }

  void _showInviteOptions(BuildContext context, String inviteCode) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Share Invite Code',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Text(
                inviteCode,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Clipboard.setData(ClipboardData(text: inviteCode));
                      Get.snackbar(
                        'Copied',
                        'Invite code copied to clipboard',
                        snackPosition: SnackPosition.BOTTOM,
                      );
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      try {
                        final smartInvite = Get.find<SmartInviteService>();
                        final auth = Get.find<AuthService>();
                        final user = auth.currentUser;
                        if (user != null) {
                          await smartInvite.shareSmartInviteLink(
                            referrerId: user.uid,
                            inviteCode: inviteCode,
                            customMessage: 'Join me on Fantasy League!',
                          );
                        } else {
                          Get.snackbar(
                            'Error',
                            'User not available for sharing',
                          );
                        }
                      } catch (e) {
                        Get.snackbar(
                          'Error',
                          'Failed to share invite code: $e',
                        );
                      }
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // YOUR TEAM
  // -------------------------------------------------------------
  Widget _buildYourTeamCard(BuildContext context, bool hasTeam) {
    return Obx(() {
      // Check for draft team status reactively
      final hasDraft = _teamController.hasDraftTeam.value;
      final draftInfo = _teamController.draftTeamInfo.value;

      Color color;
      String title;
      String subtitle;
      IconData icon;
      String buttonText;
      VoidCallback onPressed;

      if (hasTeam) {
        // User has a complete team
        color = Colors.green;
        title = 'Manage Your Team';
        subtitle = 'View and manage your fantasy team';
        icon = Icons.settings;
        buttonText = 'Open';
        onPressed = () => Get.toNamed('/team-management');
      } else if (hasDraft && draftInfo != null) {
        // User has an incomplete draft
        final playerCount = draftInfo['playerCount'] ?? 0;
        if (playerCount > 0) {
          // User has some players selected
          color = Colors.orange;
          title = 'Continue Draft';
          subtitle = 'Complete your team draft ($playerCount/11 players)';
          icon = Icons.edit;
          buttonText = 'Continue';
          onPressed = () => _continueDraftTeam(draftInfo);
        } else {
          // User has a draft but no players selected - treat as new draft
          color = Colors.purple;
          title = 'Start Drafting';
          subtitle = 'Choose an EPL team and draft your players';
          icon = Icons.edit;
          buttonText = 'Start';
          onPressed = () => Get.to(() => const EPLTeamSelectionScreen());
        }
      } else {
        // No team or draft
        color = Colors.purple;
        title = 'Draft Team';
        subtitle = 'Choose an EPL team and draft your players';
        icon = Icons.edit;
        buttonText = 'Start';
        onPressed = () => Get.to(() => const EPLTeamSelectionScreen());
      }

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(buttonText),
            ),
          ],
        ),
      );
    });
  }

  /// Continue draft team by navigating to team builder with the selected team
  void _continueDraftTeam(Map<String, dynamic> draftInfo) {
    final teamId = draftInfo['teamId'] as String?;
    final teamName = draftInfo['teamName'] as String?;

    if (teamId != null && teamName != null) {
      // Navigate to team builder with the specific team
      Get.to(
        () => TeamBuilderScreen(
          selectedTeamId: teamId,
          selectedTeamName: teamName,
          bottomNavIndex: 0, // Home index
        ),
      );
    } else {
      // Fallback to team selection screen
      Get.to(() => const EPLTeamSelectionScreen());
    }
  }

  // -------------------------------------------------------------
  // LEAGUE SHORTCUTS
  // -------------------------------------------------------------
  Widget _buildLeagueRow(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Premier League', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _quickCard(
                context,
                icon: Icons.emoji_events,
                title: 'Teams',
                subtitle: 'View all teams',
                color: Colors.purple,
                onTap: () => Get.to(() => const PremierLeagueTeamsScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickCard(
                context,
                icon: Icons.table_chart,
                title: 'Leaderboards',
                subtitle: 'View Leaderboards',
                color: Colors.blue,
                onTap: () {
                  Get.toNamed('/leaderboards');
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // UPCOMING FIXTURES
  // -------------------------------------------------------------
  Widget _buildFixtures(BuildContext context) {
    final fixturesController = _getFixturesController();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Upcoming Fixtures',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
            Obx(() {
              final fixturesController = _getFixturesController();
              final totalFixtures = fixturesController.upcomingFixtures.length;
              final displayText = totalFixtures > 3
                  ? 'Show All ($totalFixtures)'
                  : 'Show All';

              return TextButton(
                onPressed: () => _showAllFixtures(context),
                child: Text(displayText),
              );
            }),
          ],
        ),
        const SizedBox(height: 8),
        Obx(() {
          if (fixturesController.isLoading.value) {
            return SizedBox(
              height: 160,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (ctx, i) => Container(
                  width: 240,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
            );
          }

          if (fixturesController.errorMessage.value.isNotEmpty) {
            return Container(
              height: 160,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(height: 8),
                    Text(
                      'Failed to load fixtures',
                      style: TextStyle(color: Colors.red[700]),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => fixturesController.refreshFixtures(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final fixtures = fixturesController.upcomingFixtures;

          if (fixtures.isEmpty) {
            return Container(
              height: 160,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.sports_soccer, color: Colors.grey),
                    SizedBox(height: 8),
                    Text('No upcoming fixtures'),
                  ],
                ),
              ),
            );
          }

          // Show only top 3 fixtures on home screen
          final topFixtures = fixtures.take(3).toList();

          return SizedBox(
            height: 160, // Increased height to accommodate larger cards
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: topFixtures.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (ctx, i) =>
                  _buildFixtureCard(context, topFixtures[i]),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFixtureCard(BuildContext context, Map<String, dynamic> fixture) {
    final accent = AppTheme.accentColor;
    final fixturesController = _getFixturesController();

    final homeTeamName = fixture['homeTeamName'] ?? 'Home Team';
    final awayTeamName = fixture['awayTeamName'] ?? 'Away Team';
    final kickoffTime = fixturesController.formatKickoffTime(
      fixture['kickoff'],
    );
    final gameweek = fixture['gameweek'] ?? 'TBD';
    final venue = fixture['venue'] ?? 'TBD';
    final isLocked = fixturesController.isPredictionLocked(fixture);

    return Container(
      width: 240, // Increased width for better content display
      constraints: const BoxConstraints(
        minHeight: 180,
      ), // Ensure minimum height
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLocked
              ? Colors.red.withOpacity(0.3)
              : accent.withOpacity(0.2),
          width: isLocked ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _showFixtureDetails(context, fixture),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with teams and lock status
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$homeTeamName vs $awayTeamName',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 14, // Slightly smaller font
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isLocked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'LOCKED',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Kickoff time
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      kickoffTime,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Gameweek
              Row(
                children: [
                  Icon(Icons.sports_soccer, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Gameweek $gameweek',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Venue
              Row(
                children: [
                  Icon(Icons.location_on, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      venue,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFixtureDetails(BuildContext context, Map<String, dynamic> fixture) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '${fixture['homeTeamName']} vs ${fixture['awayTeamName']}',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text(
                      fixture['homeTeamName'] ?? 'Home Team',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.sports_soccer, size: 30),
                    ),
                  ],
                ),
                const Text(
                  'VS',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                Column(
                  children: [
                    Text(
                      fixture['awayTeamName'] ?? 'Away Team',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.sports_soccer, size: 30),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Get.toNamed('/predictions');
                    },
                    icon: const Icon(Icons.sports_soccer),
                    label: const Text('Make Prediction'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAllFixtures(BuildContext context) {
    final fixturesController = _getFixturesController();

    // Load all fixtures when showing the modal
    fixturesController.loadAllUpcomingFixtures();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'All Upcoming Fixtures',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => fixturesController.loadAllUpcomingFixtures(),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Obx(() {
                if (fixturesController.isLoading.value) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (fixturesController.errorMessage.value.isNotEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Failed to load fixtures',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: Colors.red[700]),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          fixturesController.errorMessage.value,
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () =>
                              fixturesController.loadAllUpcomingFixtures(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                final fixtures = fixturesController.upcomingFixtures;

                if (fixtures.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.sports_soccer, color: Colors.grey, size: 48),
                        SizedBox(height: 16),
                        Text('No upcoming fixtures available'),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: fixtures.length,
                  itemBuilder: (context, index) {
                    final fixture = fixtures[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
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
                      child: Row(
                        children: [
                          // Team names
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${fixture['homeTeamName']} vs ${fixture['awayTeamName']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Gameweek ${fixture['gameweek'] ?? 'TBD'}',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Kickoff time
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  fixturesController.formatKickoffTime(
                                    fixture['kickoff'],
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  fixture['venue'] ?? 'TBD',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                  textAlign: TextAlign.end,
                                ),
                              ],
                            ),
                          ),
                          // Action button
                          const SizedBox(width: 12),
                          IconButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _showFixtureDetails(context, fixture);
                            },
                            icon: const Icon(Icons.info_outline),
                            tooltip: 'View Details',
                          ),
                        ],
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // QUICK ACTIONS
  // -------------------------------------------------------------
  Widget _buildQuickActions(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quick Actions', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final spacing = 12.0;
            final columns = constraints.maxWidth > 680 ? 3 : 2;
            final itemWidth =
                (constraints.maxWidth - (spacing * (columns - 1))) / columns;

            final cards = <Widget>[
              _actionCard(
                height: 180,
                width: itemWidth,
                icon: Icons.analytics,
                title: 'Player Stats',
                subtitle: 'View player stats and scores',
                color: Colors.indigo,
                onTap: () => Get.toNamed('/scoring/players'),
              ),
              _actionCard(
                height: 180,
                width: itemWidth,
                icon: Icons.sports_soccer,
                title: 'Predictions',
                subtitle: 'weekly and season winner predictions',
                color: Colors.teal,
                onTap: () => Get.toNamed('/predictions'),
              ),
              _actionCard(
                height: 180,
                width: itemWidth,
                icon: Icons.emoji_events,
                title: 'prediction dashboard',
                subtitle: 'view your predictions',
                color: Colors.amber,
                onTap: () => Get.toNamed('/prediction-dashboard'),
              ),
              _actionCard(
                height: 180,
                width: itemWidth,
                icon: Icons.live_tv,
                title: 'Live Matches',
                subtitle: 'Track live updates',
                color: Colors.red,
                onTap: () => Get.toNamed('/live-matches'),
              ),
              _actionCard(
                height: 180,
                width: itemWidth,
                icon: Icons.admin_panel_settings,
                title: 'Weekly Endpoints',
                subtitle: 'Manage weekly points and standings',
                color: Colors.purple,
                onTap: () => Get.to(() => const WeeklyEndpointsScreen()),
              ),
            ];

            return Wrap(spacing: spacing, runSpacing: spacing, children: cards);
          },
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // Reusable Cards
  // -------------------------------------------------------------
  Widget _quickCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(subtitle),
          ],
        ),
      ),
    );
  }

  Widget _actionCard({
    required double height,
    required double width,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: height,
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: color.withOpacity(0.18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(subtitle, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // Logout
  // -------------------------------------------------------------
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
              Get.snackbar(
                'Logging out...',
                'You are signed out',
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
