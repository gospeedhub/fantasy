import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../controllers/points_controller.dart';
import '../../controllers/referral_controller.dart';
import '../../controllers/fixtures_controller.dart';
import '../../controllers/drafting_points_controller.dart';
import '../../controllers/scoring_controller.dart';
import '../../controllers/weekly_performance_controller.dart';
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

    // Initialize WeeklyPerformanceController for current week and rank data
    if (!Get.isRegistered<WeeklyPerformanceController>()) {
      Get.put(WeeklyPerformanceController(), permanent: true);
    }

    // Ensure controllers are initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _safeFind<ReferralController>()?.loadReferralStats();
      _safeFind<DraftingPointsController>()?.loadDraftingPointsStatus();

      // Initialize WeeklyPerformanceController for current week and rank data
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        weeklyController.loadAvailableGameweeks();
        weeklyController.loadCurrentGameweek();
      }
    });
  }

  void _startAutoSlide() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        try {
          _currentPage = (_currentPage + 1) % 3;
          _carouselController.nextPage(
            duration: const Duration(milliseconds: 900),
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
              // ============== TOP: Points + Invite Section ==============
              _buildPointsInviteSection(
                context,
                referralController,
                pointsCtrl!,
              ),
              const SizedBox(height: 20),

              // ============== Dynamic Welcome Section ==============
              _buildDynamicWelcomeSection(context, hasTeam),
              const SizedBox(height: 20),

              // ============== Your Team ==============
              // Dynamic team card that shows different content based on team status:
              // - No team: Shows "Draft Team" card
              // - Incomplete draft: Shows "Continue Draft" or "Start Drafting" card
              // - Complete team: Hides card completely (access via bottom nav "My Team" tab)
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
            height: 170, // Card height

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
      _buildRewardsCard(context),
      _buildPointsCard(context),
      _buildPrizesCard(context),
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
      case 0: // Rewards card
        Get.toNamed('/leaderboards');
        break;
      case 1: // Points card
        Get.to(() => const PremierLeagueTeamsScreen());
        break;
      case 2: // Prizes card
        _showAllFixtures(context);
        break;
    }
  }

  // Reusable FantasyCard widget inspired by event/ticketing apps
  Widget FantasyCard({
    required String bgImage,
    required String title,
    required String subtitle,
    required String location,
    required String dateRange,

    required Color accentColor,
  }) {
    return GestureDetector(
      onTap: () {
        Get.snackbar(
          '[COMING SOON] Feature Coming Soon!',
          'This exciting feature is in development. Stay tuned!',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              // Background Image
              Container(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(bgImage),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              // Dark Gradient Overlay
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.2),
                      Colors.black.withOpacity(0.7),
                    ],
                  ),
                ),
              ),
              // Floating Action Button (Top Right)

              // Main Content
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Main Title with Icon
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Subtitle
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const Spacer(),
                    // Details Row
                    Row(
                      children: [
                        // Location Info
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on,
                                color: accentColor,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  location,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Date/Season Info
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.schedule,
                                color: accentColor,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  dateRange,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the welcome and rewards card for the home screen carousel.
  ///
  /// This card serves as the primary welcome message for new users and highlights
  /// the core fantasy league features including team drafting, point earning,
  /// and reward unlocking. It uses a gold accent color to emphasize the premium
  /// nature of the fantasy league experience.
  ///
  /// [context] The build context for the widget
  /// Returns a FantasyCard widget with welcome content and styling
  Widget _buildRewardsCard(BuildContext context) {
    return FantasyCard(
      bgImage: 'lib/assets/images/Onscreen/premmier.jpg',
      title: "Welcome to the Challenge!🏆",
      subtitle:
          "Draft your Team, Earn points, climb the ranks & unlock exciting rewards.",
      location: "Fantasy League",
      dateRange: "Season 2025/26",

      accentColor: const Color(0xFFFFD700), // Gold
    );
  }

  // Card 2: Points & Engagement
  Widget _buildPointsCard(BuildContext context) {
    return FantasyCard(
      bgImage: 'lib/assets/images/Onscreen/teams.jpg',
      title: "Score Big, Rise Higher! ⚽🔥",
      subtitle: "Predict matches, invite friends & collect points.",
      location: "20 Teams Competing",
      dateRange: "Weekly Fixtures",

      accentColor: const Color(0xFF00FF88), // Bright green
    );
  }

  // Card 3: Prizes & Leaderboards
  Widget _buildPrizesCard(BuildContext context) {
    return FantasyCard(
      bgImage: 'lib/assets/images/Onscreen/matches.jpg',
      title: "Real Prizes Await 🎁",
      subtitle: "Compete for weekly & seasonal grand prizes.",
      location: "Global Leaderboard",
      dateRange: "Every Game Week",

      accentColor: const Color(0xFFFF6B35), // Orange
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
      padding: const EdgeInsets.all(20),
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
      child: _buildPointsCardGrid(context, referralController, pointsCtrl),
    );
  }

  Widget _buildPointsCardGrid(
    BuildContext context,
    ReferralController? referralController,
    PointsController pointsCtrl,
  ) {
    return Obx(() {
      return Column(
        children: [
          // Top row: Your Points and Total Points side by side
          Row(
            children: [
              // Your Points
              Expanded(
                child: _buildPointsGridItem(
                  label: 'Your Points',
                  value: _getUserPoints(referralController, pointsCtrl),
                  isLarge: true,
                ),
              ),
              const SizedBox(width: 16),
              // Total Points
              Expanded(
                child: _buildPointsGridItem(
                  label: 'Total Points',
                  value: _getTotalPoints(referralController, pointsCtrl),
                  isLarge: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Line separator
          Container(height: 1, color: Colors.white.withOpacity(0.3)),
          const SizedBox(height: 16),
          // Bottom row: Rank and Current Week
          Row(
            children: [
              // Rank
              Expanded(
                child: _buildPointsGridItem(
                  label: 'Rank',
                  value: _getUserRank(referralController),
                  isLarge: false,
                ),
              ),
              const SizedBox(width: 16),
              // Current Week
              Expanded(
                child: _buildPointsGridItem(
                  label: 'Current Week',
                  value: _getCurrentWeek(),
                  isLarge: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Action buttons row: View More and Share
          Row(
            children: [
              Spacer(),
              // Share Button
              _buildShareButton(),
              const SizedBox(width: 12),
              // View More Button
              _buildViewMoreButton(),
            ],
          ),
        ],
      );
    });
  }

  Widget _buildPointsGridItem({
    required String label,
    required String value,
    required bool isLarge,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: isLarge ? 24 : 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildViewMoreButton() {
    return GestureDetector(
      onTap: () => Get.toNamed('/points-analysis'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'View More',
              style: GoogleFonts.poppins(
                color: AppTheme.primaryColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward, color: AppTheme.primaryColor, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildShareButton() {
    return GestureDetector(
      onTap: _sharePoints,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Share',
              style: GoogleFonts.poppins(
                color: AppTheme.primaryColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sharePoints() {
    // Get current points data
    final referralController = _safeFind<ReferralController>();
    final pointsController = _safeFind<PointsController>();

    String userPoints = '0';
    String userRank = _getUserRank(referralController);

    if (referralController != null) {
      final stats = referralController.stats.value;
      if (stats != null) {
        userPoints = '${stats.totalPoints}';
      }
    } else if (pointsController != null) {
      userPoints = '${pointsController.totalPoints.value}';
    }

    // Create share message
    final shareMessage =
        '''
🏆 Fantasy League Achievement! 🏆

📊 My Current Stats:
• Total Points: $userPoints
• Current Rank: $userRank
• Current Week: ${_getCurrentWeek()}

Join me in the Fantasy League challenge! 
Download the app and start building your dream team! 🚀

#FantasyLeague #PremierLeague #Football
''';

    // Show share options
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Share Your Achievement',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              shareMessage,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Get.back();
                      Get.snackbar(
                        'Copied!',
                        'Achievement text copied to clipboard',
                        backgroundColor: Colors.green,
                        colorText: Colors.white,
                        icon: const Icon(Icons.check, color: Colors.white),
                      );
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy Text'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Get.back();
                      Get.snackbar(
                        'Coming Soon!',
                        'Social media sharing will be available soon',
                        backgroundColor: Colors.orange,
                        colorText: Colors.white,
                        icon: const Icon(Icons.info, color: Colors.white),
                      );
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryColor,
                      side: BorderSide(color: AppTheme.primaryColor),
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

  String _getUserPoints(
    ReferralController? referralController,
    PointsController pointsCtrl,
  ) {
    if (referralController != null) {
      final stats = referralController.stats.value;
      if (stats != null) {
        return '${stats.totalPoints}';
      }
    }
    return '${pointsCtrl.totalPoints.value}';
  }

  String _getTotalPoints(
    ReferralController? referralController,
    PointsController pointsCtrl,
  ) {
    final draftingController = _safeFind<DraftingPointsController>();
    if (draftingController != null) {
      return '${draftingController.totalPoints.value}';
    }
    return '1,234'; // Fallback value as shown in image
  }

  String _getUserRank(ReferralController? referralController) {
    // Try to get rank from WeeklyPerformanceController (same as fantasy rankings)
    final weeklyController = _safeFind<WeeklyPerformanceController>();
    if (weeklyController != null &&
        weeklyController.weeklyStandings.isNotEmpty) {
      final authService = Get.find<AuthService>();
      final currentUser = authService.currentUser;

      if (currentUser != null) {
        // Find user's rank in weekly standings (same logic as fantasy rankings)
        for (final standing in weeklyController.weeklyStandings) {
          if (standing['userId'] == currentUser.uid) {
            final rank = standing['rank'] ?? 0;
            if (rank > 0) {
              return '${rank}${_getOrdinalSuffix(rank)}';
            }
          }
        }
        // User not found in weekly standings - not ranked yet
        return '--';
      }
    }

    // Try to get rank from scoring controller leaderboard
    final scoringController = _safeFind<ScoringController>();
    if (scoringController != null && scoringController.leaderboard.isNotEmpty) {
      final authService = Get.find<AuthService>();
      final currentUser = authService.currentUser;

      if (currentUser != null) {
        // Find user's position in leaderboard
        for (int i = 0; i < scoringController.leaderboard.length; i++) {
          final entry = scoringController.leaderboard[i];
          if (entry['userId'] == currentUser.uid ||
              entry['userEmail'] == currentUser.email) {
            return '${i + 1}${_getOrdinalSuffix(i + 1)}';
          }
        }
        // User not found in leaderboard - not ranked yet
        return '--';
      }
    }

    // Fallback to referral-based ranking if available
    if (referralController != null) {
      final stats = referralController.stats.value;
      if (stats != null && stats.referralLevel > 0) {
        return '${stats.referralLevel}${_getOrdinalSuffix(stats.referralLevel)}';
      }
    }

    // If no standings data is available yet, show --
    if (weeklyController != null && weeklyController.weeklyStandings.isEmpty) {
      return '--';
    }

    return '--'; // Show -- if not ranked yet
  }

  String _getCurrentWeek() {
    // Use the same logic as fantasy ranking system
    final weeklyController = _safeFind<WeeklyPerformanceController>();
    if (weeklyController != null &&
        weeklyController.availableGameweeks.isNotEmpty) {
      // Use the latest available gameweek (same as fantasy rankings)
      final currentWeek = weeklyController.availableGameweeks.last;
      return 'Week $currentWeek';
    }

    // Fallback to currentGameweek from API
    if (weeklyController != null &&
        weeklyController.currentGameweek.value > 0) {
      return 'Week ${weeklyController.currentGameweek.value}';
    }

    // Fallback to fixtures controller
    final fixturesController = _safeFind<FixturesController>();
    if (fixturesController != null &&
        fixturesController.currentGameweek.value > 0) {
      return 'Week ${fixturesController.currentGameweek.value}';
    }

    // Calculate current week based on actual date as final fallback
    final calculatedWeek = _calculateCurrentWeekFromDate();
    if (calculatedWeek > 0) {
      return 'Week $calculatedWeek';
    }

    return 'Week 12'; // Fallback value as shown in image
  }

  /// Calculate current week based on Premier League 2025/26 season dates
  int _calculateCurrentWeekFromDate() {
    try {
      // Premier League 2025/26 season configuration
      final seasonStart = DateTime(2025, 8, 15); // August 15, 2025
      final now = DateTime.now();

      // If we're before the season starts, return 1
      if (now.isBefore(seasonStart)) {
        return 1;
      }

      // Calculate weeks since season start
      final daysSinceStart = now.difference(seasonStart).inDays;
      final weeksSinceStart = (daysSinceStart / 7).floor();
      final currentWeek = (weeksSinceStart + 1).clamp(
        1,
        38,
      ); // Premier League has 38 gameweeks

      return currentWeek;
    } catch (e) {
      print('Error calculating current week from date: $e');
      return 0;
    }
  }

  String _getOrdinalSuffix(int number) {
    if (number >= 11 && number <= 13) {
      return 'th';
    }
    switch (number % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  // -------------------------------------------------------------
  // YOUR TEAM
  // -------------------------------------------------------------
  Widget _buildYourTeamCard(BuildContext context, bool hasTeam) {
    return Obx(() {
      // Check for draft team status reactively
      final hasDraft = _teamController.hasDraftTeam.value;
      final draftInfo = _teamController.draftTeamInfo.value;

      // Check if team is complete (has saved team and is in view mode)
      final isTeamComplete = hasTeam && _teamController.isViewMode.value;

      // Hide entire card if team is complete
      // Complete teams should access management via bottom navigation "My Team" tab
      if (isTeamComplete) {
        return const SizedBox.shrink();
      }

      Color color;
      String title;
      String subtitle;
      IconData icon;
      String buttonText;
      VoidCallback onPressed;

      if (hasTeam) {
        // User has a complete team (but not in view mode - should not reach here due to above check)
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
                icon: Icons.sports_soccer,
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
                icon: Icons.sports_soccer,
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
