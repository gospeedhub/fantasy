import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import '../../controllers/fixtures_controller.dart';
import '../../controllers/prediction_controller.dart';
import '../../controllers/home_controller.dart';
import '../../services/home_service.dart';
import '../../theme/theme.dart';
import '../../utils/network_config.dart';
import 'home_widgets.dart';
import '../../services/toast_service.dart';

/// Right sidebar for tablet/desktop home screen
/// Contains: Prediction banner, Upcoming fixtures, Quick actions
class HomeRightSidebar extends StatelessWidget {
  const HomeRightSidebar({super.key});

  /// Calculate responsive right sidebar width based on screen size
  double _getResponsiveRightSidebarWidth(double screenWidth) {
    // Tablet
    if (screenWidth < 1100) {
      return 260;
    }

    // Small desktop
    if (screenWidth < 1300) {
      return 290;
    }

    // Medium desktop
    if (screenWidth < 1500) {
      return 310;
    }

    // Large desktop
    if (screenWidth < 1700) {
      return 330;
    }

    // Ultra-wide screens
    return 350;
  }

  @override
  Widget build(BuildContext context) {
    // Responsive sidebar width that scales with screen size
    final screenWidth = MediaQuery.of(context).size.width;
    final rightsidebarwidth = _getResponsiveRightSidebarWidth(screenWidth);

    return Container(
      width: rightsidebarwidth,
      margin: const EdgeInsets.only(right: 8, left: 8),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Points/Invite section (moved from center on desktop)
              if (Get.isRegistered<HomeController>())
                GetBuilder<HomeController>(
                  builder: (controller) =>
                      _buildPointsInviteSection(context, controller),
                ),
              if (Get.isRegistered<HomeController>())
                const SizedBox(height: 16),

              // Fixtures section
              _buildFixturesSection(context),
              const SizedBox(height: 16),

              // Quick Actions section
              _buildQuickActionsSection(context),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFixturesSection(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Icon(
                  Icons.sports_soccer,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  'Upcoming Fixtures',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Fixtures list (5 items)
          _buildFixturesList(context),

          // View all button - full width
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _showAllFixturesDialog(context),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                ),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
                ),
                backgroundColor: Colors.transparent,
              ),
              child: Text(
                'View All Fixtures',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFixturesList(BuildContext context) {
    FixturesController? fixturesController;
    try {
      fixturesController = Get.find<FixturesController>();
    } catch (e) {
      debugPrint('FixturesController not found: $e');
    }

    if (fixturesController == null) {
      return _buildEmptyState(context, 'Fixtures unavailable');
    }

    return Obx(() {
      if (fixturesController!.isLoading.value) {
        return const SizedBox(
          height: 150,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }

      if (fixturesController.errorMessage.value.isNotEmpty) {
        return SizedBox(
          height: 150,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  'Failed to load fixtures',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => fixturesController?.refreshFixtures(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }

      final fixtures = fixturesController.upcomingFixtures;

      if (fixtures.isEmpty) {
        return _buildEmptyState(context, 'No upcoming fixtures');
      }

      // Show only 3 fixtures in sidebar
      final displayFixtures = fixtures.take(3).toList();

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: displayFixtures.asMap().entries.map((entry) {
          final index = entry.key;
          final fixture = entry.value;
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < displayFixtures.length - 1 ? 10 : 0,
            ),
            child: _buildFixtureCard(context, fixture, fixturesController!),
          );
        }).toList(),
      );
    });
  }

  Widget _buildEmptyState(BuildContext context, String message) {
    return SizedBox(
      height: 120,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.sports_soccer,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFixtureCard(
    BuildContext context,
    Map<String, dynamic> fixture,
    FixturesController controller,
  ) {
    final homeTeam = fixture['homeTeamName'] ?? 'Home';
    final awayTeam = fixture['awayTeamName'] ?? 'Away';
    final kickoff = controller.formatKickoffTime(fixture['kickoff']);
    final gameweek = fixture['week'] ?? fixture['gameweek'] ?? 'TBD';
    final isLocked = controller.isPredictionLocked(fixture);

    return InkWell(
      onTap: () => _showFixtureDetails(context, fixture),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isLocked
                ? Colors.red.withOpacity(0.4)
                : Theme.of(context).colorScheme.outline.withOpacity(0.15),
            width: isLocked ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$homeTeam vs $awayTeam',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isLocked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'LOCKED',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.schedule, size: 14, color: AppTheme.accentColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    kickoff,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'GW$gameweek',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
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

  /// Show fixture details dialog with prediction option or countdown
  void _showFixtureDetails(BuildContext context, Map<String, dynamic> fixture) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Match title
              Text(
                '${fixture['homeTeamName']} vs ${fixture['awayTeamName']}',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              // Teams display
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildTeamDisplay(
                    context,
                    fixture['homeTeamName'] ?? 'Home',
                    logoUrl: fixture['homeTeamLogo']?.toString(),
                  ),
                  Text(
                    'VS',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  _buildTeamDisplay(
                    context,
                    fixture['awayTeamName'] ?? 'Away',
                    logoUrl: fixture['awayTeamLogo']?.toString(),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Prediction button or countdown
              _buildPredictionSection(context),

              const SizedBox(height: 16),

              // Close button
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Close',
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamDisplay(
    BuildContext context,
    String teamName, {
    String? logoUrl,
  }) {
    final resolved = NetworkConfig.resolveTeamLogoUrl(logoUrl);
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[700]
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: resolved != null && resolved.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: Image.network(
                    resolved,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.sports_soccer,
                      size: 30,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[400]
                          : Colors.grey[600],
                    ),
                  ),
                )
              : Icon(
                  Icons.sports_soccer,
                  size: 30,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 100,
          child: Text(
            teamName,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildPredictionSection(BuildContext context) {
    try {
      if (!Get.isRegistered<PredictionController>()) {
        return const SizedBox.shrink();
      }

      final predictionController = Get.find<PredictionController>();
      final isWindowOpen = predictionController.isPredictionWindowOpen();

      if (isWindowOpen) {
        // Show predict button
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Get.toNamed('/predictions');
            },
            icon: const Icon(Icons.sports_soccer),
            label: Text(
              'Make Prediction',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      } else {
        // Show countdown
        final timeUntilOpen = predictionController
            .getTimeUntilPredictionWindowOpens();
        final countdownText = timeUntilOpen != null && !timeUntilOpen.isNegative
            ? predictionController.formatCountdown(timeUntilOpen)
            : 'Soon';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.schedule, size: 20, color: Colors.orange.shade700),
              const SizedBox(width: 10),
              Text(
                'Predictions open in $countdownText',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.orange.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  /// Show all fixtures in a floating dialog instead of bottom sheet
  void _showAllFixturesDialog(BuildContext context) {
    FixturesController? fixturesController;
    try {
      fixturesController = Get.find<FixturesController>();
    } catch (e) {
      debugPrint('FixturesController not found: $e');
      return;
    }

    fixturesController.loadAllUpcomingFixtures();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 500,
          height: MediaQuery.of(context).size.height * 0.7,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // Header
              Row(
                children: [
                  Icon(Icons.sports_soccer, color: AppTheme.primaryColor),
                  const SizedBox(width: 12),
                  Text(
                    'All Upcoming Fixtures',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
              ),
              const SizedBox(height: 16),

              // Fixtures list
              Expanded(
                child: Obx(() {
                  if (fixturesController!.isLoading.value) {
                    return const Center(child: CircularProgressIndicator());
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
                            'No upcoming fixtures',
                            style: GoogleFonts.poppins(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: fixtures.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (ctx, i) => _buildDialogFixtureCard(
                      context,
                      fixtures[i],
                      fixturesController!,
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDialogFixtureCard(
    BuildContext context,
    Map<String, dynamic> fixture,
    FixturesController controller,
  ) {
    final homeTeam = fixture['homeTeamName'] ?? 'Home';
    final awayTeam = fixture['awayTeamName'] ?? 'Away';
    final kickoff = controller.formatKickoffTime(fixture['kickoff']);
    final gameweek = fixture['week'] ?? fixture['gameweek'] ?? 'TBD';
    final venue = fixture['venue'] ?? 'TBD';
    final isLocked = controller.isPredictionLocked(fixture);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isLocked
              ? Colors.red.withOpacity(0.3)
              : Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$homeTeam vs $awayTeam',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (isLocked)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'LOCKED',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.schedule, size: 14, color: AppTheme.accentColor),
                    const SizedBox(width: 6),
                    Text(
                      kickoff,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: AppTheme.accentColor,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        venue,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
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
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'GW$gameweek',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsSection(BuildContext context) {
    HomeService? homeService;
    try {
      homeService = Get.find<HomeService>();
    } catch (e) {
      debugPrint('HomeService not found: $e');
    }

    final actions = homeService?.getQuickActionsData() ?? [];

    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                const Icon(
                  Icons.flash_on,
                  color: AppTheme.accentColor,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  'Quick Actions',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Action buttons - full width, vertical list
          Builder(
            builder: (context) {
              final bool isLargeScreen =
                  MediaQuery.of(context).size.width >= 768;
              final double actionGap = isLargeScreen ? 12 : 0;
              return Column(
                children: actions.asMap().entries.map((entry) {
                  final index = entry.key;
                  final action = entry.value;
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index == actions.length - 1 ? 0 : actionGap,
                    ),
                    child: _buildQuickActionButton(
                      context,
                      icon: _getIconFromString(
                        action['icon']?.toString() ?? 'sports_soccer',
                      ),
                      label: action['title']?.toString() ?? 'Action',
                      color: _getColorFromString(
                        action['color']?.toString() ?? 'purple',
                      ),
                      onTap: () =>
                          Get.toNamed(action['route']?.toString() ?? '/'),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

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

  /// Build points/invite section (moved from center on desktop)
  Widget _buildPointsInviteSection(
    BuildContext context,
    HomeController controller,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.brandBlue,
        borderRadius: BorderRadius.circular(12),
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
                : Text(
                    controller.cachedCurrentWeek.value.isNotEmpty
                        ? controller.cachedCurrentWeek.value
                        : 'Week 1',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
            const SizedBox(height: 12),

            // Your Points, Weekly Rank, and Season Rank in a row
            Row(
              children: [
                Expanded(
                  child: isLoading
                      ? _buildShimmerPointsItem(context, 'Your Points')
                      : PointsGridItem(
                          label: 'Your Points',
                          value: controller.cachedUserPoints.value.isNotEmpty
                              ? controller.cachedUserPoints.value
                              : '0',
                          isLarge: false,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: isLoading
                      ? _buildShimmerPointsItem(context, 'Weekly')
                      : PointsGridItem(
                          label: 'Weekly',
                          value: controller.cachedUserRank.value.isNotEmpty
                              ? controller.cachedUserRank.value
                              : 'Pending',
                          isLarge: false,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: isLoading
                      ? _buildShimmerPointsItem(context, 'Season')
                      : PointsGridItem(
                          label: 'Season',
                          value:
                              controller.cachedUserSeasonRank.value.isNotEmpty
                              ? controller.cachedUserSeasonRank.value
                              : 'Pending',
                          isLarge: false,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Divider line
            Container(
              height: 1,
              color: Theme.of(context).colorScheme.surface.withOpacity(0.3),
            ),
            const SizedBox(height: 12),

            // Centered action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: ActionButton(
                    text: 'Invite',
                    icon: Icons.share,
                    onTap: () => _sharePoints(),
                    textColor: AppTheme.brandBlue,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ActionButton(
                    text: 'View More',
                    icon: Icons.arrow_forward,
                    onTap: () => Get.toNamed('/points-analysis'),
                    textColor: AppTheme.brandBlue,
                  ),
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

  /// Share points functionality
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
}
