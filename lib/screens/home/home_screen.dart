import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:async';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/auth_service.dart';
import '../../services/activity_tracking_service.dart';
import '../../services/toast_service.dart';
import '../../controllers/home_controller.dart';
import '../../services/home_service.dart';
import '../../controllers/fixtures_controller.dart';
import '../../utils/network_config.dart';
import '../premier_league/premier_league_teams_screen.dart';
// import '../league/epl_team_selection_screen.dart';
import '../fantasy_team/team_creation_screen.dart';
import '../fantasy_team/team_builder_screen.dart';
import '../../widgets/home/home_widgets.dart';
import '../../widgets/home/team_card.dart';
import '../../widgets/home/welcome_carousel.dart';
import '../../widgets/home/home_right_sidebar.dart';
import '../../widgets/predictions/prediction_countdown_banner.dart';
import '../../controllers/prediction_controller.dart';
import '../../routes/app_router.dart';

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

    return GetBuilder<HomeController>(
      builder: (controller) => Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: RefreshIndicator(
          onRefresh: () => controller.refreshAllData(),
          child: _buildBodyWithSidebar(context, controller),
        ),
      ),
    );
  }

  /// Build body with optional right sidebar for large screens
  Widget _buildBodyWithSidebar(
    BuildContext context,
    HomeController controller,
  ) {
    final isDesktop = Responsive.isDesktop(context);

    if (isDesktop) {
      // Large screen: perfectly centered main content + relative right sidebar
      return Stack(
        children: [
          // Center content
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: Responsive.maxContentWidth(context),
              child: _buildBody(context, controller),
            ),
          ),

          // Right sidebar (positioned relative to center)
          Positioned(
            left:
                (MediaQuery.of(context).size.width * 0.5) +
                (Responsive.maxContentWidth(context) * 0.5) +
                2,
            top: 8,
            bottom: 0,
            child: const Align(
              alignment: Alignment.topCenter,
              child: HomeRightSidebar(),
            ),
          ),
        ],
      );
    }

    // Mobile: just the main content
    return _buildBody(context, controller);
  }

  /// Build the app bar

  /// Build the main body content - always shows content immediately
  Widget _buildBody(BuildContext context, HomeController controller) {
    return RefreshIndicator(
      onRefresh: () => controller.refreshAllData(),
      child: _buildMainContent(context, controller),
    );
  }

  /// Build the main content list
  Widget _buildMainContent(BuildContext context, HomeController controller) {
    // Helper to hide scrollbars
    Widget noScrollbar({required Widget child}) {
      return ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: child,
      );
    }

    // On mobile & tablet: everything is in constrained layout
    if (!Responsive.isDesktop(context)) {
      return noScrollbar(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(
                  context,
                ).copyWith(top: 8.0),
                child: Column(
                  children: [
                    // User's points summary with invite functionality
                    _buildPointsInviteSection(context, controller),
                    SizedBox(
                      height: Responsive.responsiveSpacing(context) * 1.5,
                    ),

                    // Welcome carousel with rotating cards and navigation
                    _buildDynamicWelcomeSection(context, controller),
                    SizedBox(
                      height: Responsive.responsiveSpacing(context) * 1.5,
                    ),

                    // Prediction countdown banner
                    const PredictionCountdownBanner(
                      showOnPredictionsScreen: false,
                    ),
                    const SizedBox(height: 2.0),

                    // Rest of content
                    _buildContentBelowCarousel(context, controller),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      // Desktop/Tablet: constraints handled by _buildBodyWithSidebar
      return noScrollbar(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: Responsive.responsivePadding(context).copyWith(top: 8.0),
            child: Column(
              children: [
                // Prediction countdown banner (moved to top on desktop)
                const PredictionCountdownBanner(showOnPredictionsScreen: false),
                const SizedBox(height: 2.0),

                // Welcome carousel with rotating cards and navigation
                _buildDynamicWelcomeSection(context, controller),
                SizedBox(height: Responsive.responsiveSpacing(context) * 2.5),

                // Rest of content (fixtures & quick actions are in right sidebar)
                _buildContentBelowCarousel(context, controller),
              ],
            ),
          ),
        ),
      );
    }
  }

  /// Build content that appears below the carousel
  Widget _buildContentBelowCarousel(
    BuildContext context,
    HomeController controller,
  ) {
    final showSidebar = Responsive.isDesktop(context);

    return Column(
      children: [
        // Team management card - shows draft status and team actions
        // Only show if team config exists and showCard is true
        Obx(() {
          final isLoading = controller.isTeamLoading.value;

          if (isLoading) {
            return const SizedBox.shrink();
          }

          final teamConfig = controller.cachedTeamConfig;
          final showCard = teamConfig['showCard'] == true;

          if (teamConfig.isNotEmpty && showCard) {
            return TeamCard(
              teamConfig: teamConfig,
              onManageTeam: () => Get.toNamed('/team-management'),
              onContinueDraft: () =>
                  _continueDraftTeam(teamConfig['draftInfo']),
              onStartDraft: () => Get.to(() => const TeamCreationScreen()),
            );
          }
          return const SizedBox.shrink();
        }),
        SizedBox(
          height: Responsive.isDesktop(context)
              ? Responsive.responsiveSpacing(context) * 1.0
              : Responsive.responsiveSpacing(context) * 2.5,
        ),

        // Premier League navigation shortcuts (teams, standings, etc.)
        _buildLeagueRow(context),

        // Only show fixtures and quick actions on mobile/tablet (they're in sidebar on desktop)
        if (!showSidebar) ...[
          SizedBox(height: Responsive.responsiveSpacing(context) * 2.5),

          // Upcoming match fixtures with prediction options
          _buildFixtures(context),
          SizedBox(height: Responsive.responsiveSpacing(context) * 2.5),

          // Quick action buttons for common tasks
          _buildQuickActions(context),
        ],
      ],
    );
  }

  /// Creates the user's points display card with invite functionality
  /// Shows total points, current rank, and current gameweek
  Widget _buildPointsInviteSection(
    BuildContext context,
    HomeController controller,
  ) {
    // On desktop/tablet: edge-to-edge with internal padding, on mobile: with padding and border radius
    final isDesktopTablet =
        Responsive.isDesktop(context) || Responsive.isTablet(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktopTablet
            ? (Responsive.isTablet(context) ? 20.0 : 24.0)
            : Responsive.responsivePadding(context).horizontal,
        vertical: isDesktopTablet
            ? Responsive.responsiveSpacing(context) *
                  1.0 // reduced vertical padding on large screens
            : Responsive.responsivePadding(context).vertical,
      ),
      decoration: BoxDecoration(
        color: AppTheme.brandBlue,
        borderRadius: BorderRadius.circular(isDesktopTablet ? 12 : 16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandBlue.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() {
        final isLoading = controller.isPointsLoading.value;
        // Also treat as loading if data is default '0'/N/A AND we are arguably early in lifecycle
        // But isPointsLoading should handle it.

        return Column(
          children: [
            // Game Week Title at the top
            isLoading
                ? Shimmer.fromColors(
                    baseColor: Colors.white.withOpacity(0.4),
                    highlightColor: Colors.white.withOpacity(0.8),
                    child: Container(
                      width: 80,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  )
                : controller.cachedCurrentWeek.value.isEmpty
                ? Shimmer.fromColors(
                    baseColor: Colors.white.withOpacity(0.4),
                    highlightColor: Colors.white.withOpacity(0.8),
                    child: Container(
                      width: 80,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  )
                : Text(
                    controller.cachedCurrentWeek.value,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
            SizedBox(height: Responsive.responsiveSpacing(context)),

            // Your Points, Weekly Rank, and Season Rank in a row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child:
                      (isLoading || controller.cachedUserPoints.value == '--')
                      ? _buildShimmerPointsItem(context, 'Your Points')
                      : PointsGridItem(
                          label: 'Your Points',
                          value: controller.cachedUserPoints.value,
                          isLarge: false,
                        ),
                ),
                Expanded(
                  child: (isLoading || controller.cachedUserRank.value == '--')
                      ? _buildShimmerPointsItem(context, 'Weekly Rank')
                      : PointsGridItem(
                          label: 'Weekly Rank',
                          value: controller.cachedUserRank.value,
                          isLarge: false,
                        ),
                ),
                Expanded(
                  child:
                      (isLoading ||
                          controller.cachedUserSeasonRank.value == '--')
                      ? _buildShimmerPointsItem(context, 'Season Rank')
                      : PointsGridItem(
                          label: 'Season Rank',
                          value: controller.cachedUserSeasonRank.value,
                          isLarge: false,
                        ),
                ),
              ],
            ),
            SizedBox(height: Responsive.responsiveSpacing(context)),

            // Divider line
            Container(
              height: 1,
              color: Theme.of(context).colorScheme.surface.withOpacity(0.3),
            ),
            SizedBox(height: Responsive.responsiveSpacing(context)),

            // Centered action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ActionButton(
                  text: 'Invite',
                  icon: Icons.share,
                  onTap: () => _sharePoints(),
                  textColor: AppTheme.brandBlue,
                ),
                const SizedBox(width: 12),
                ActionButton(
                  text: 'View More',
                  icon: Icons.arrow_forward,
                  onTap: () => Get.toNamed('/points-analysis'),
                  textColor: AppTheme.brandBlue,
                ),
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _buildShimmerPointsItem(BuildContext context, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.white.withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 8),
        Shimmer.fromColors(
          baseColor: Colors.white.withOpacity(0.4),
          highlightColor: Colors.white.withOpacity(0.8),
          child: Container(
            width: 40,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ],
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 20,
              tablet: 22,
              desktop: 24,
            ),
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: shortcuts.asMap().entries.map((entry) {
            final index = entry.key;
            final shortcut = entry.value;
            final isLast = index == shortcuts.length - 1;

            return Expanded(
              child: Container(
                margin: EdgeInsets.only(right: isLast ? 0 : 12),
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

                return Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          'Upcoming Fixtures',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 20,
                              tablet: 22,
                              desktop: 24,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => _showAllFixtures(context),
                          child: Builder(
                            builder: (context) => Text(
                              'Show All',
                              style: TextStyle(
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
                      ],
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context)),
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
                        height: Responsive.isMobile(context)
                            ? 180
                            : Responsive.isTablet(context)
                            ? 220
                            : 250,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: fixtures.length >= 3 ? 3 : fixtures.length,
                          separatorBuilder: (_, __) => Builder(
                            builder: (context) => SizedBox(
                              width:
                                  Responsive.responsiveSpacing(context) * 1.5,
                            ),
                          ),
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
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.sports_soccer,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 20,
              tablet: 22,
              desktop: 24,
            ),
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
        LayoutBuilder(
          builder: (context, constraints) {
            final spacing = Responsive.responsiveSpacing(context) * 1.5;
            // Responsive columns: mobile=2, tablet=3, desktop=4
            final columns = Responsive.isMobile(context)
                ? 2
                : Responsive.isTablet(context)
                ? 3
                : 3;
            final itemWidth =
                (constraints.maxWidth - (spacing * (columns - 1))) / columns;

            final cards = actions.map((action) {
              // Calculate appropriate height based on screen size - mobile unchanged, tablet/desktop reduced
              final baseHeight = Responsive.isMobile(context)
                  ? 200.0
                  : Responsive.isTablet(context)
                  ? 200.0
                  : 220.0;
              return ActionCard(
                height: baseHeight,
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
        ToastService.showInfo('This feature is under development.');
        break;
      case '/premier-league-teams':
        Get.to(() => const PremierLeagueTeamsScreen());
        break;
      case '/tutorial/preview':
        String userName = 'Challenger';
        try {
          if (Get.isRegistered<AuthService>()) {
            final user = Get.find<AuthService>().currentUser;
            if (user != null &&
                user.displayName != null &&
                user.displayName!.isNotEmpty) {
              userName = user.displayName!;
            }
          }
        } catch (e) {
          debugPrint('Error getting user name: $e');
        }

        Get.toNamed(
          AppRoutes.tutorialPreview,
          arguments: {
            'title': 'Welcome $userName!',
            'description':
                'Here is your video instruction to help you master using the application.',
          },
        );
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

    return Builder(
      builder: (context) => Container(
        width: Responsive.isMobile(context)
            ? 240
            : Responsive.isTablet(context)
            ? 280
            : 300,
        height: Responsive.isMobile(context)
            ? 180
            : Responsive.isTablet(context)
            ? 220
            : 250,
        constraints: BoxConstraints(
          minHeight: Responsive.isMobile(context)
              ? 180
              : Responsive.isTablet(context)
              ? 220
              : 250,
        ),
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
          child: Builder(
            builder: (context) => Padding(
              padding: Responsive.responsivePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.max,
                children: [
                  // Header with teams and lock status
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$homeTeamName vs $awayTeamName',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isLocked)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal:
                                Responsive.responsiveSpacing(context) * 0.75,
                            vertical:
                                Responsive.responsiveSpacing(context) * 0.25,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'LOCKED',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 8,
                                tablet: 9,
                                desktop: 10,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),

                  // Kickoff time
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: Responsive.responsiveIconSize(context) * 0.7,
                        color: accent,
                      ),
                      SizedBox(
                        width: Responsive.responsiveSpacing(context) * 0.75,
                      ),
                      Expanded(
                        child: Text(
                          kickoffTime,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w500,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: Responsive.responsiveSpacing(context) * 0.75,
                  ),

                  // Gameweek
                  Row(
                    children: [
                      Icon(
                        Icons.sports_soccer,
                        size: Responsive.responsiveIconSize(context) * 0.7,
                        color: accent,
                      ),
                      SizedBox(
                        width: Responsive.responsiveSpacing(context) * 0.75,
                      ),
                      Expanded(
                        child: Text(
                          'Week $gameweek',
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
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: Responsive.responsiveSpacing(context) * 0.75,
                  ),

                  // Venue
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: Responsive.responsiveIconSize(context) * 0.7,
                        color: accent,
                      ),
                      SizedBox(
                        width: Responsive.responsiveSpacing(context) * 0.75,
                      ),
                      Expanded(
                        child: Text(
                          venue,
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

      // Validate only teamName is required for mixed teams
      if (teamName != null && teamName.isNotEmpty) {
        Get.to(
          () => TeamBuilderScreen(
            selectedTeamId: teamId, // Can be null for mixed teams
            selectedTeamName: teamName,
            bottomNavIndex: 0,
          ),
        );
        return;
      }
    }
    Get.to(() => const TeamCreationScreen());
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child:
                            fixture['homeTeamLogo'] != null &&
                                fixture['homeTeamLogo'].toString().isNotEmpty
                            ? Image.network(
                                fixture['homeTeamLogo'].toString().startsWith(
                                      'http',
                                    )
                                    ? fixture['homeTeamLogo'].toString()
                                    : '${NetworkConfig.backendUrl}${fixture['homeTeamLogo']}',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.sports_soccer, size: 30),
                              )
                            : const Icon(
                                Icons.sports_soccer,
                                size: 30,
                                color: Colors.grey,
                              ),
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child:
                            fixture['awayTeamLogo'] != null &&
                                fixture['awayTeamLogo'].toString().isNotEmpty
                            ? Image.network(
                                fixture['awayTeamLogo'].toString().startsWith(
                                      'http',
                                    )
                                    ? fixture['awayTeamLogo'].toString()
                                    : '${NetworkConfig.backendUrl}${fixture['awayTeamLogo']}',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.sports_soccer, size: 30),
                              )
                            : const Icon(
                                Icons.sports_soccer,
                                size: 30,
                                color: Colors.grey,
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Only show prediction button when window is open
            Builder(
              builder: (context) {
                try {
                  if (!Get.isRegistered<PredictionController>()) {
                    // Controller not registered, don't show button
                    return const SizedBox.shrink();
                  }

                  final predictionController = Get.find<PredictionController>();
                  final isWindowOpen = predictionController
                      .isPredictionWindowOpen();

                  if (isWindowOpen) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      child: Row(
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
                    );
                  } else {
                    // Show countdown until predictions open with live updates
                    return _PredictionCountdownWidget(
                      predictionController: predictionController,
                    );
                  }
                } catch (e) {
                  // If controller not found, show button anyway (fallback)
                  return Row(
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
                  );
                }
              },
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
      ToastService.showError('Fixtures service not available.');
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
        ToastService.showError('Service not available.');
      }
    } catch (e) {
      ToastService.showError('Couldn\'t share the invite. Try again.');
    }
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

/// Widget that displays a live countdown until prediction window opens
/// Updates every second, similar to the prediction countdown banner
class _PredictionCountdownWidget extends StatefulWidget {
  final PredictionController predictionController;

  const _PredictionCountdownWidget({required this.predictionController});

  @override
  State<_PredictionCountdownWidget> createState() =>
      _PredictionCountdownWidgetState();
}

class _PredictionCountdownWidgetState
    extends State<_PredictionCountdownWidget> {
  Timer? _countdownTimer;
  String _countdownText = 'Calculating...';

  @override
  void initState() {
    super.initState();
    _updateCountdown();
    // Update countdown every second
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateCountdown();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _updateCountdown() {
    try {
      // Use controller's method to get time until prediction window opens
      final timeUntilWindowOpens = widget.predictionController
          .getTimeUntilPredictionWindowOpens();

      if (timeUntilWindowOpens != null && !timeUntilWindowOpens.isNegative) {
        setState(() {
          _countdownText = widget.predictionController.formatCountdown(
            timeUntilWindowOpens,
          );
        });
      } else {
        setState(() {
          _countdownText = 'Soon';
        });
      }
    } catch (e) {
      setState(() {
        _countdownText = 'Soon';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.schedule, size: 18, color: Colors.orange.shade700),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Predictions open in $_countdownText',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.orange.shade700,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
