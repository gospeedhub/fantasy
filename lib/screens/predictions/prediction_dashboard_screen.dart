import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../utils/network_config.dart';
import '../../controllers/prediction_controller.dart';
import '../../controllers/prediction_dashboard_controller.dart';
import '../../widgets/skeleton_widgets.dart';
import '../../routes/app_router.dart';
import 'prediction_results_screen.dart';

class PredictionDashboardScreen extends StatefulWidget {
  const PredictionDashboardScreen({Key? key}) : super(key: key);

  @override
  State<PredictionDashboardScreen> createState() =>
      _PredictionDashboardScreenState();
}

class _PredictionDashboardScreenState extends State<PredictionDashboardScreen> {
  late final PredictionController _predictionController;
  late final PredictionDashboardController _dashboardController;

  @override
  void initState() {
    super.initState();
    _predictionController = Get.find<PredictionController>();
    _dashboardController = Get.put(PredictionDashboardController());
  }

  Future<void> _loadData() async {
    try {
      await _dashboardController.loadDashboardData();
      await _predictionController.getUpcomingMatchesForPrediction();
      await _predictionController.getPremierLeagueTeams(silent: true);
    } catch (e) {
      // Keep quiet in release; show in debug
      debugPrint('[ERROR] Error loading prediction dashboard data: $e');
    }
  }

  String? _rawLogoUrlForTeamId(String teamId) {
    if (teamId.isEmpty) return null;
    for (final t in _predictionController.teams) {
      if (t['id']?.toString() == teamId) {
        final logo = t['logo']?.toString() ?? t['logoUrl']?.toString();
        if (logo != null && logo.isNotEmpty) return logo;
      }
    }
    return null;
  }

  Widget _buildSeasonPredictedTeamBadge(BuildContext context, String teamId) {
    final resolved = NetworkConfig.resolveTeamLogoUrl(
      _rawLogoUrlForTeamId(teamId),
    );
    final size = Responsive.isMobile(context)
        ? 36.0
        : Responsive.isTablet(context)
        ? 40.0
        : 44.0;
    final iconSize = Responsive.isMobile(context)
        ? 20.0
        : Responsive.isTablet(context)
        ? 22.0
        : 24.0;
    if (resolved != null && resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          resolved,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              Icon(Icons.sports_soccer, color: Colors.blue, size: iconSize),
        ),
      );
    }
    return Icon(Icons.sports_soccer, color: Colors.blue, size: iconSize);
  }

  Widget _buildWeeklyTeamBadge(
    BuildContext context,
    String teamId, {
    required Color fallbackColor,
  }) {
    final resolved = NetworkConfig.resolveTeamLogoUrl(
      _rawLogoUrlForTeamId(teamId),
    );
    final size = Responsive.isMobile(context)
        ? 24.0
        : Responsive.isTablet(context)
        ? 26.0
        : 28.0;
    if (resolved != null && resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.network(
          resolved,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Icon(
            Icons.sports_soccer,
            color: fallbackColor,
            size: size * 0.75,
          ),
        ),
      );
    }
    return Icon(Icons.sports_soccer, color: fallbackColor, size: size * 0.75);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'Prediction Dashboard',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
      ),
      body: Obx(() {
        final plTeamCount = _predictionController.teams.length;
        if (_dashboardController.isLoading.value ||
            _predictionController.isLoading.value) {
          return const PredictionDashboardSkeleton();
        }

        return RefreshIndicator(
          key: ValueKey<int>(plTeamCount),
          onRefresh: _loadData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: Responsive.responsivePadding(context),

            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.maxContentWidth(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatsOverviewGrid(),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 24.0
                          : Responsive.isTablet(context)
                          ? 32.0
                          : 40.0,
                    ),
                    _buildSeasonPredictionSection(),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 24.0
                          : Responsive.isTablet(context)
                          ? 32.0
                          : 40.0,
                    ),
                    _buildWeeklyPredictionsSection(),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 24.0
                          : Responsive.isTablet(context)
                          ? 32.0
                          : 40.0,
                    ),
                    _buildQuickActionsSection(), // redesigned to remove overflow & ellipses
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ---------------------------
  // Stats Overview (2-column grid)
  // ---------------------------
  Widget _buildStatsOverviewGrid() {
    final stats = _dashboardController.predictionStats.value;
    final totalPreds =
        (stats?.totalSeasonPredictions ?? 0) +
        (stats?.totalWeeklyPredictions ?? 0);
    final accuracy = stats?.accuracyPercentage != null
        ? '${stats!.accuracyPercentage.toStringAsFixed(1)}%'
        : '0%';
    final points = (stats?.totalPointsEarned ?? 0).toString();

    final items = <_StatItem>[
      _StatItem(
        'Total Predictions',
        '$totalPreds',
        Icons.sports_soccer,
        Colors.blue,
      ),
      _StatItem('Accuracy', accuracy, Icons.track_changes, Colors.green),
      _StatItem('Points Earned', points, Icons.stars, Colors.amber),
      _StatItem(
        'Rank',
        _dashboardController.userRank.value,
        Icons.emoji_events,
        Colors.orange,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Performance Overview',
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
        SizedBox(
          height: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 22.0,
        ),
        GridView.builder(
          itemCount: items.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: Responsive.gridCrossAxisCount(
              context,
              mobile: 2,
              tablet: 2,
              desktop: 4,
            ),
            mainAxisExtent:
                (Responsive.isMobile(context)
                    ? 165.0
                    : Responsive.isTablet(context)
                    ? 190.0
                    : 210.0) *
                MediaQuery.of(context).textScaleFactor,
            mainAxisSpacing: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 22.0,
            crossAxisSpacing: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 22.0,
          ),
          itemBuilder: (_, i) => _buildStatCard(items[i]),
        ),
      ],
    );
  }

  Widget _buildStatCard(_StatItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(
              Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 10.0,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? item.color.withOpacity(0.2)
                  : item.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.icon,
              color: item.color,
              size: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 22.0
                  : 20.0,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 10.0
                : Responsive.isTablet(context)
                ? 12.0
                : 12.0,
          ),
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 20,
                tablet: 22,
                desktop: 20,
              ),
              fontWeight: FontWeight.bold,
              color: item.color,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 5.0,
          ),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ---------------------------
  // Season Winner Prediction
  // ---------------------------
  Widget _buildSeasonPredictionSection() {
    final seasonPrediction = _dashboardController.currentSeasonPrediction.value;

    return Container(
      width: double.infinity,
      padding: Responsive.responsivePadding(context),

      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header (overflow-safe)
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.blue.withOpacity(0.2)
                      : Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.emoji_events,
                  color: Colors.blue,
                  size: Responsive.isMobile(context)
                      ? 20.0
                      : Responsive.isTablet(context)
                      ? 22.0
                      : 24.0,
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
                child: Text(
                  'Season Winner',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 18,
                      tablet: 19,
                      desktop: 20,
                    ),
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              if (seasonPrediction == null)
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () => _navigateToPredictions(1),
                      icon: Icon(
                        Icons.add,
                        size: Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 18.0
                            : 20.0,
                      ),
                      label: Text(
                        'Predict',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.blue,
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
                              ? 10.0
                              : 12.0,
                        ),
                        minimumSize: Size(
                          0,
                          Responsive.isMobile(context)
                              ? 36.0
                              : Responsive.isTablet(context)
                              ? 40.0
                              : 44.0,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),

          if (seasonPrediction != null) ...[
            Container(
              padding: Responsive.responsivePadding(context),

              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.blue.withOpacity(0.1)
                    : Colors.blue.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.blue.withOpacity(0.3)
                      : Colors.blue.withOpacity(0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Team row (overflow-safe)
                  Row(
                    children: [
                      _buildSeasonPredictedTeamBadge(
                        context,
                        seasonPrediction.predictedTeamId,
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 10.0
                            : 12.0,
                      ),
                      Expanded(
                        child: Text(
                          seasonPrediction.predictedTeamName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 16,
                              tablet: 17,
                              desktop: 18,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (seasonPrediction.predictedGoals != null) ...[
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    Text(
                      'Predicted Goals: ${seasonPrediction.predictedGoals}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (seasonPrediction.topScorer != null) ...[
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 4.0
                          : Responsive.isTablet(context)
                          ? 6.0
                          : 8.0,
                    ),
                    Text(
                      'Top Scorer: ${seasonPrediction.topScorer}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: Responsive.responsivePadding(context),

              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.grey.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey.withOpacity(0.3)
                      : Colors.grey.withOpacity(0.2),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: Responsive.isMobile(context)
                        ? 28.0
                        : Responsive.isTablet(context)
                        ? 32.0
                        : 36.0,
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 16.0,
                  ),
                  Text(
                    'No season winner prediction made yet',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------
  // Weekly Predictions (overflow-safe rows)
  // ---------------------------
  Widget _buildWeeklyPredictionsSection() {
    final weeklyPredictions = _dashboardController.weeklyPredictions;
    final unpredictedMatches = _predictionController.upcomingMatches;

    return Container(
      width: double.infinity,
      padding: Responsive.responsivePadding(context),

      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row (overflow-safe)
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.orange.withOpacity(0.2)
                      : Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.sports_soccer,
                  color: Colors.orange,
                  size: Responsive.isMobile(context)
                      ? 20.0
                      : Responsive.isTablet(context)
                      ? 22.0
                      : 24.0,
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
                child: Text(
                  'Weekly Matches',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 18,
                      tablet: 19,
                      desktop: 20,
                    ),
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: Responsive.isMobile(context)
                      ? 10.0
                      : Responsive.isTablet(context)
                      ? 12.0
                      : 14.0,
                  vertical: Responsive.isMobile(context)
                      ? 6.0
                      : Responsive.isTablet(context)
                      ? 8.0
                      : 10.0,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${unpredictedMatches.length} available',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    color: Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),

          if (weeklyPredictions.isNotEmpty) ...[
            ...weeklyPredictions.take(3).map((prediction) {
              return Container(
                margin: EdgeInsets.only(
                  bottom: Responsive.isMobile(context)
                      ? 10.0
                      : Responsive.isTablet(context)
                      ? 12.0
                      : 16.0,
                ),
                padding: Responsive.responsivePadding(context),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.orange.withOpacity(0.1)
                      : Colors.orange.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.orange.withOpacity(0.3)
                        : Colors.orange.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    _buildWeeklyTeamBadge(
                      context,
                      prediction.homeTeamId,
                      fallbackColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 6.0
                          : Responsive.isTablet(context)
                          ? 8.0
                          : 10.0,
                    ),
                    // Home name
                    Expanded(
                      child: Text(
                        prediction.homeTeamName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    // Score chip (constrained)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: Responsive.isMobile(context)
                            ? 56.0
                            : Responsive.isTablet(context)
                            ? 64.0
                            : 72.0,
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 10.0
                              : 12.0,
                          vertical: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 6.0
                              : 8.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            prediction.predictedScoreDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 12,
                                tablet: 13,
                                desktop: 14,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    // Away name
                    Expanded(
                      child: Text(
                        prediction.awayTeamName,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 6.0
                          : Responsive.isTablet(context)
                          ? 8.0
                          : 10.0,
                    ),
                    _buildWeeklyTeamBadge(
                      context,
                      prediction.awayTeamId,
                      fallbackColor: Theme.of(context).colorScheme.onSurface,
                    ),
                  ],
                ),
              );
            }).toList(),
            if (weeklyPredictions.length > 3) ...[
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 4.0
                    : Responsive.isTablet(context)
                    ? 6.0
                    : 8.0,
              ),
              Center(
                child: TextButton(
                  onPressed: () => _navigateToPredictionResults(),
                  child: Text(
                    'View all ${weeklyPredictions.length} predictions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.grey.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey.withOpacity(0.3)
                      : Colors.grey.withOpacity(0.2),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No match predictions yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------
  // Quick Actions (redesigned: no overflow, no ellipses)
  // ---------------------------
  Widget _buildQuickActionsSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = 12.0;
        final itemWidth = (constraints.maxWidth - spacing) / 2; // 2 columns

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
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),

            // Wrap lays out two items per row based on computed width, grows in height as needed.
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: _buildActionCard(
                    '+ Predict',
                    'Create new predictions',
                    Icons.add_circle,
                    Colors.blue,
                    () => _navigateToPredictions(0),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildActionCard(
                    'View Results',
                    'See prediction results',
                    Icons.analytics,
                    Colors.green,
                    () => _navigateToPredictionResults(),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildActionCard(
                    'Live Matches',
                    'Track live match updates',
                    Icons.live_tv,
                    Colors.red,
                    () => _navigateToLiveMatches(),
                  ),
                ),
                // Keep grid symmetry; easy to add a fourth action later
                SizedBox(
                  width: itemWidth,
                  child: Opacity(
                    opacity: 0.0,
                    child: _buildActionCard(
                      'Placeholder',
                      '—',
                      Icons.more_horiz,
                      Colors.grey,
                      () {},
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildActionCard(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: BoxConstraints(
          minHeight:
              (Responsive.isMobile(context)
                  ? 140.0
                  : Responsive.isTablet(context)
                  ? 150.0
                  : 160.0) *
              MediaQuery.of(context).textScaleFactor,
        ), // enough room for full text
        padding: Responsive.responsivePadding(context),

        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(
                Responsive.isMobile(context)
                    ? 12.0
                    : Responsive.isTablet(context)
                    ? 14.0
                    : 16.0,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? color.withOpacity(0.2)
                    : color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: color,
                size: Responsive.isMobile(context)
                    ? 24.0
                    : Responsive.isTablet(context)
                    ? 26.0
                    : 28.0,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 10.0
                  : Responsive.isTablet(context)
                  ? 12.0
                  : 14.0,
            ),
            // No ellipsis: wrap fully within the card width
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 16,
                  tablet: 17,
                  desktop: 18,
                ),
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 4.0
                  : Responsive.isTablet(context)
                  ? 6.0
                  : 8.0,
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 12,
                  tablet: 13,
                  desktop: 14,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToPredictions(int initialIndex) {
    Get.toNamed(
      AppRoutes.predictions,
      arguments: {'initialIndex': initialIndex},
    );
  }

  void _navigateToPredictionResults() {
    Get.to(() => const PredictionResultsScreen());
  }

  void _navigateToLiveMatches() {
    Get.toNamed('${AppRoutes.liveMatches}?from=predictionDashboard');
  }
}

// Helper model for stats grid
class _StatItem {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  _StatItem(this.title, this.value, this.icon, this.color);
}
