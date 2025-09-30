import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../services/auth_service.dart';
import '../../services/activity_tracking_service.dart';
import '../../controllers/home_controller.dart';
import '../../services/home_service.dart';
import '../../controllers/fixtures_controller.dart';
import '../premier_league/premier_league_teams_screen.dart';
import '../league/epl_team_selection_screen.dart';
import '../fantasy_team/team_builder_screen.dart';
import '../../widgets/home/home_widgets.dart';
import '../../widgets/home/team_card.dart';
import '../../widgets/home/welcome_carousel.dart';

/// Refactored HomeScreen that focuses only on UI rendering
/// Business logic is handled by HomeController
/// Data access is handled by HomeService
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Initialize controllers safely
    if (!Get.isRegistered<HomeController>()) {
      Get.put(HomeController(), permanent: true);
    }
    if (!Get.isRegistered<HomeService>()) {
      Get.put(HomeService(), permanent: true);
    }

    // Track home screen view safely
    try {
      if (Get.isRegistered<ActivityTrackingService>()) {
        Get.find<ActivityTrackingService>().trackScreenViewWithWelcomeBack(
          'home',
          context,
        );
      }
    } catch (e) {
      // Handle tracking error gracefully
      debugPrint('Activity tracking error: $e');
    }

    return GetX<HomeController>(
      builder: (controller) => Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: _buildAppBar(context),
        body: _buildBody(context, controller),
      ),
    );
  }

  /// Build the app bar
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    // Safely get auth service
    AuthService? authService;
    try {
      authService = Get.find<AuthService>();
    } catch (e) {
      debugPrint('AuthService not found: $e');
    }

    final accent = AppTheme.accentColor;

    return AppBar(
      backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      title: authService != null
          ? Obx(() {
              final user = authService!.currentUser;
              final name = user?.displayName?.trim().isNotEmpty == true
                  ? user!.displayName!
                  : 'Manager';

              return Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: accent.withOpacity(0.2),
                    backgroundImage: user?.photoURL != null
                        ? NetworkImage(user!.photoURL!)
                        : null,
                    child: user?.photoURL == null
                        ? Icon(Icons.person, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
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
                          name,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            })
          : Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: accent.withOpacity(0.2),
                  child: Icon(Icons.person, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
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
                        'Manager',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      actions: [
        PopupMenuButton<String>(
          icon: Icon(
            Icons.more_vert,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : Colors.white,
          ),
          onSelected: (value) {
            if (value == 'logout' && authService != null) {
              _showLogoutDialog(context, authService);
            } else if (value == 'profile') {
              Get.toNamed('/profile');
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(
                    Icons.person,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Profile',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  Icon(
                    Icons.logout,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Logout',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Build the main body content - always shows content immediately
  Widget _buildBody(BuildContext context, HomeController controller) {
    return RefreshIndicator(
      onRefresh: () => controller.refreshAllData(),
      child: _buildMainContent(context, controller),
    );
  }

  /// Build the main content list
  Widget _buildMainContent(BuildContext context, HomeController controller) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // User's points summary with invite functionality
        _buildPointsInviteSection(context, controller),
        const SizedBox(height: 20),

        // Welcome carousel with rotating cards and navigation
        _buildDynamicWelcomeSection(context, controller),
        const SizedBox(height: 20),

        // Team management card - shows draft status and team actions
        // Only show if team config exists and showCard is true
        Obx(() {
          final teamConfig = controller.cachedTeamConfig;
          final showCard = teamConfig['showCard'] == true;
          
          if (teamConfig.isNotEmpty && showCard) {
            return TeamCard(
              teamConfig: teamConfig,
              onManageTeam: () => Get.toNamed('/team-management'),
              onContinueDraft: () => _continueDraftTeam(
                teamConfig['draftInfo'],
              ),
              onStartDraft: () =>
                  Get.to(() => const EPLTeamSelectionScreen()),
            );
          }
          return const SizedBox.shrink();
        }),

        const SizedBox(height: 20),

        // Premier League navigation shortcuts (teams, standings, etc.)
        _buildLeagueRow(context),
        const SizedBox(height: 20),

        // Upcoming match fixtures with prediction options
        _buildFixtures(context),
        const SizedBox(height: 20),

        // Quick action buttons for common tasks
        _buildQuickActions(context),
      ],
    );
  }

  /// Creates the user's points display card with invite functionality
  /// Shows total points, current rank, and current gameweek
  Widget _buildPointsInviteSection(
    BuildContext context,
    HomeController controller,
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
      child: Column(
        children: [
          // Game Week Title at the top
          Text(
            controller.cachedCurrentWeek.value.isNotEmpty
                ? ' ${controller.cachedCurrentWeek.value}'
                : 'Week 1',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),

          // Your Points, Weekly Rank, and Season Rank in a row
          Row(
            children: [
              Expanded(
                child: PointsGridItem(
                  label: 'Your Points',
                  value: controller.cachedUserPoints.value.isNotEmpty
                      ? controller.cachedUserPoints.value
                      : '0',
                  isLarge: false,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PointsGridItem(
                  label: 'Weekly',
                  value: controller.cachedUserRank.value.isNotEmpty
                      ? controller.cachedUserRank.value
                      : 'N/A',
                  isLarge: false,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PointsGridItem(
                  label: 'Season',
                  value: controller.cachedUserSeasonRank.value.isNotEmpty
                      ? controller.cachedUserSeasonRank.value
                      : 'N/A',
                  isLarge: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Divider line
          Container(
            height: 1,
            color: Theme.of(context).colorScheme.surface.withOpacity(0.3),
          ),
          const SizedBox(height: 16),

          // Centered action buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ActionButton(
                text: 'Invite',
                icon: Icons.share,
                onTap: () => _sharePoints(),
              ),
              const SizedBox(width: 12),
              ActionButton(
                text: 'View More',
                icon: Icons.arrow_forward,
                onTap: () => Get.toNamed('/points-analysis'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Creates the welcome carousel with rotating promotional cards
  /// Includes auto-sliding functionality and tap navigation
  Widget _buildDynamicWelcomeSection(
    BuildContext context,
    HomeController controller,
  ) {
    // Safely get home service
    HomeService? homeService;
    try {
      homeService = Get.find<HomeService>();
    } catch (e) {
      debugPrint('HomeService not found: $e');
    }

    final cardsData = homeService?.getWelcomeCardsData() ?? [];

    return WelcomeCarousel(
      cardsData: cardsData,
      onCardTap: (index) {
        if (index < cardsData.length) {
          final route = cardsData[index]['route']?.toString() ?? '/';
          _handleWelcomeCardTap(route);
        }
      },
    );
  }

  /// Creates the Premier League navigation shortcuts row
  /// Displays quick access cards for teams, standings, and league info
  Widget _buildLeagueRow(BuildContext context) {
    // Safely get home service
    HomeService? homeService;
    try {
      homeService = Get.find<HomeService>();
    } catch (e) {
      debugPrint('HomeService not found: $e');
    }

    final shortcuts = homeService?.getLeagueShortcutsData() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Premier League',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: shortcuts.map((shortcut) {
            return Expanded(
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                child: QuickCard(
                  icon: _getIconFromString(
                    shortcut['icon']?.toString() ?? 'sports_soccer',
                  ),
                  title: shortcut['title']?.toString() ?? 'Unknown',
                  subtitle: shortcut['subtitle']?.toString() ?? 'Unknown',
                  color: _getColorFromString(
                    shortcut['color']?.toString() ?? 'purple',
                  ),
                  onTap: () =>
                      Get.toNamed(shortcut['route']?.toString() ?? '/'),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  /// Creates the upcoming fixtures section with horizontal scrolling
  /// Shows next 3 matches with prediction options and lock status
  Widget _buildFixtures(BuildContext context) {
    // Safely get fixtures controller
    FixturesController? fixturesController;
    try {
      fixturesController = Get.find<FixturesController>();
    } catch (e) {
      debugPrint('FixturesController not found: $e');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fixturesController != null
            ? Obx(() {
                final fixtures = fixturesController!.upcomingFixtures;
                final totalFixtures = fixtures.length;
                final displayText = totalFixtures > 3
                    ? 'Show All ($totalFixtures)'
                    : 'Show All';

                return Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          'Upcoming Fixtures',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => _showAllFixtures(context),
                          child: Text(displayText),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Show fixtures based on state (matching provided code behavior)
                    if (fixturesController.isLoading.value)
                      // Show loading state with skeleton placeholders
                      SizedBox(
                        height: 160,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: 3,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (ctx, i) => Container(
                            width: 240,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.outline,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        ),
                      )
                    else if (fixturesController.errorMessage.value.isNotEmpty)
                      // Show error state with retry button
                      Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Theme.of(
                              context,
                            ).colorScheme.error.withOpacity(0.3),
                          ),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Failed to load fixtures',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: () =>
                                    fixturesController?.refreshFixtures(),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (fixtures.isEmpty)
                      // Show no fixtures state
                      Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.sports_soccer,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 8),
                              const Text('No upcoming fixtures'),
                            ],
                          ),
                        ),
                      )
                    else
                      // Show actual fixtures
                      SizedBox(
                        height: 160,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: fixtures.take(3).length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (ctx, i) =>
                              _buildFixtureCard(context, fixtures[i]),
                        ),
                      ),
                  ],
                );
              })
            : Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.sports_soccer, color: Colors.grey),
                      SizedBox(height: 8),
                      Text('Fixtures unavailable'),
                    ],
                  ),
                ),
              ),
      ],
    );
  }

  /// Creates the quick actions section with common task buttons
  /// Displays shortcuts for predictions, team management, and league features
  Widget _buildQuickActions(BuildContext context) {
    // Safely get home service
    HomeService? homeService;
    try {
      homeService = Get.find<HomeService>();
    } catch (e) {
      debugPrint('HomeService not found: $e');
    }

    final actions = homeService?.getQuickActionsData() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 12.0;
            final columns = constraints.maxWidth > 680 ? 3 : 2;
            final itemWidth =
                (constraints.maxWidth - (spacing * (columns - 1))) / columns;

            final cards = actions.map((action) {
              return ActionCard(
                height: 180,
                width: itemWidth,
                icon: _getIconFromString(
                  action['icon']?.toString() ?? 'sports_soccer',
                ),
                title: action['title']?.toString() ?? 'Unknown',
                subtitle: action['subtitle']?.toString() ?? 'Unknown',
                color: _getColorFromString(
                  action['color']?.toString() ?? 'purple',
                ),
                onTap: () => Get.toNamed(action['route']?.toString() ?? '/'),
              );
            }).toList();

            return Wrap(spacing: spacing, runSpacing: spacing, children: cards);
          },
        ),
      ],
    );
  }

  /// Handles navigation when welcome carousel cards are tapped
  /// Routes to appropriate screens based on card type
  void _handleWelcomeCardTap(String route) {
    // Handle null or empty routes safely
    if (route.isEmpty) {
      debugPrint('Warning: Empty route provided to _handleWelcomeCardTap');
      return;
    }

    switch (route) {
      case 'coming_soon':
        // Show snackbar for "See How" button
        Get.snackbar(
          'Coming Soon',
          'This feature is under development',
          snackPosition: SnackPosition.TOP,
          backgroundColor: AppTheme.primaryColor,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
        break;
      case '/premier-league-teams':
        Get.to(() => const PremierLeagueTeamsScreen());
        break;
      default:
        Get.toNamed(route);
    }
  }

  /// Creates an individual fixture card with match details
  /// Shows team names, kickoff time, venue, and lock status
  Widget _buildFixtureCard(BuildContext context, Map<String, dynamic> fixture) {
    final accent = AppTheme.accentColor;

    // Safely get fixtures controller
    FixturesController? fixturesController;
    try {
      fixturesController = Get.find<FixturesController>();
    } catch (e) {
      debugPrint('FixturesController not found: $e');
    }

    final homeTeamName = fixture['homeTeamName'] ?? 'Home Team';
    final awayTeamName = fixture['awayTeamName'] ?? 'Away Team';
    final kickoffTime =
        fixturesController?.formatKickoffTime(fixture['kickoff']) ?? 'TBD';
    // Use 'week' field from backend, with fallback to 'gameweek' for backward compatibility
    final gameweekValue = fixture['week'] ?? fixture['gameweek'];
    final gameweek = gameweekValue?.toString() ?? 'TBD';
    
    final venue = fixture['venue'] ?? 'TBD';
    final isLocked = fixturesController?.isPredictionLocked(fixture) ?? false;

    return Container(
      width: 240,
      constraints: const BoxConstraints(minHeight: 180),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLocked
              ? Colors.red.withOpacity(0.3)
              : accent.withOpacity(0.2),
          width: isLocked ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Theme.of(context).colorScheme.shadow.withOpacity(0.05),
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
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface,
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
                      child: Text(
                        'LOCKED',
                        style: GoogleFonts.poppins(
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
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface,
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
                      'Week $gameweek',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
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
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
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

  /// Navigates to team draft continuation based on draft status
  /// Routes to appropriate draft screen or team selection
  void _continueDraftTeam(Map<String, dynamic>? draftInfo) {
    if (draftInfo != null) {
      final teamId = draftInfo['teamId'] as String?;
      final teamName = draftInfo['teamName'] as String?;

      if (teamId != null && teamName != null) {
        Get.to(
          () => TeamBuilderScreen(
            selectedTeamId: teamId,
            selectedTeamName: teamName,
            bottomNavIndex: 0,
          ),
        );
        return;
      }
    }
    Get.to(() => const EPLTeamSelectionScreen());
  }

  /// Shows detailed fixture information in a modal bottom sheet
  /// Displays team details and provides prediction navigation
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
                color: Theme.of(context).colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '${fixture['homeTeamName']} vs ${fixture['awayTeamName']}',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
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
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]
                            : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.sports_soccer,
                        size: 30,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[400]
                            : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                Text(
                  'VS',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Column(
                  children: [
                    Text(
                      fixture['awayTeamName'] ?? 'Away Team',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]
                            : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.sports_soccer,
                        size: 30,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[400]
                            : Colors.grey[600],
                      ),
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

  /// Shows all upcoming fixtures in a scrollable modal
  /// Displays complete fixture list with refresh functionality
  void _showAllFixtures(BuildContext context) {
    // Safely get fixtures controller
    FixturesController? fixturesController;
    try {
      fixturesController = Get.find<FixturesController>();
    } catch (e) {
      debugPrint('FixturesController not found: $e');
      Get.snackbar('Error', 'Fixtures service not available');
      return;
    }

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
                color: Theme.of(context).colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'All Upcoming Fixtures',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      fixturesController?.loadAllUpcomingFixtures(),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: fixturesController != null
                  ? Obx(() {
                      if (fixturesController!.isLoading.value) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (fixturesController.errorMessage.value.isNotEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(context).colorScheme.error,
                                size: 48,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Failed to load fixtures',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                fixturesController.errorMessage.value,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: () => fixturesController
                                    ?.loadAllUpcomingFixtures(),
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                        );
                      }

                      final fixtures = fixturesController.upcomingFixtures;

                      if (fixtures.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.sports_soccer,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                size: 48,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No upcoming fixtures available',
                                style: GoogleFonts.poppins(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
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
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.black.withOpacity(0.2)
                                      : Theme.of(
                                          context,
                                        ).colorScheme.shadow.withOpacity(0.05),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${fixture['homeTeamName']} vs ${fixture['awayTeamName']}',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Week ${fixture['week'] ?? fixture['gameweek'] ?? 'TBD'}',
                                        style: GoogleFonts.poppins(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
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
                                        fixturesController?.formatKickoffTime(
                                              fixture['kickoff'],
                                            ) ??
                                            'TBD',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        fixture['venue'] ?? 'TBD',
                                        style: GoogleFonts.poppins(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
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
                    })
                  : const Center(child: Text('Fixtures service not available')),
            ),
          ],
        ),
      ),
    );
  }

  /// Shares points invite using the smart invite service
  /// Generates personalized invite message with user's points
  void _sharePoints() async {
    try {
      if (Get.isRegistered<HomeService>()) {
        final homeService = Get.find<HomeService>();
        await homeService.sharePointsInvite();
      } else {
        Get.snackbar('Error', 'Service not available');
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to share invite link: $e');
    }
  }

  /// Shows logout confirmation dialog
  /// Handles user logout with confirmation prompt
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

  /// Converts string color names to Flutter Color objects
  /// Maps common color names to their corresponding Flutter colors
  Color _getColorFromString(String colorString) {
    switch (colorString.toLowerCase()) {
      case 'purple':
        return Colors.purple;
      case 'blue':
        return Colors.blue;
      case 'green':
        return Colors.green;
      case 'red':
        return Colors.red;
      case 'orange':
        return Colors.orange;
      case 'indigo':
        return Colors.indigo;
      case 'teal':
        return Colors.teal;
      case 'amber':
        return Colors.amber;
      default:
        return Colors.purple;
    }
  }

  /// Converts string icon names to Flutter IconData
  /// Maps common icon names to their corresponding Flutter icons
  IconData _getIconFromString(String iconString) {
    switch (iconString.toLowerCase()) {
      case 'sports_soccer':
        return Icons.sports_soccer;
      case 'table_chart':
        return Icons.table_chart;
      case 'analytics':
        return Icons.analytics;
      case 'live_tv':
        return Icons.live_tv;
      default:
        return Icons.sports_soccer;
    }
  }
}
