import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/main_app_bar.dart';
import '../../models/user_team_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/point_analysis_model.dart';
import '../../services/premier_league_service.dart';
import '../../services/scoring_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/point_analysis/overview_card.dart';
import '../../widgets/point_analysis/weekly_trends_tab.dart';
import '../../widgets/point_analysis/point_sources_tab.dart';
import '../../widgets/point_analysis/distribution_tab.dart';
import '../../widgets/point_analysis/data_sources_tab.dart';
import '../../routes/app_router.dart';

class TeamStatisticsScreen extends StatefulWidget {
  const TeamStatisticsScreen({super.key});

  @override
  State<TeamStatisticsScreen> createState() => _TeamStatisticsScreenState();
}

class _TeamStatisticsScreenState extends State<TeamStatisticsScreen>
    with TickerProviderStateMixin {
  final PremierLeagueService _premierLeagueService = PremierLeagueService();
  final ScoringService _scoringService = ScoringService();

  late AnimationController _animationController;
  late Animation<double> _fadeIn;

  UserTeam? _team;
  List<PremierLeaguePlayer> _selectedPlayers = [];
  List<PremierLeaguePlayer> _substitutes = [];
  bool _isLoading = true;
  Map<String, dynamic>? _teamStats;

  // Point analysis data
  List<WeeklyPoints> _weeklyData = [];
  List<PointSource> _pointSources = [];
  List<DataSource> _dataSources = [];
  final ScrollController _scrollController = ScrollController();
  double _appBarOpacity = 0.0;

  void _navigateBackToTeamManagement() {
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Get.back();
      return;
    }
    Get.offAllNamed(AppRoutes.teamManagement);
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeIn = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _scrollController.addListener(_onScroll);
    _initializeTeam();
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final newOpacity = (offset / 100).clamp(0.0, 1.0);
    if (newOpacity != _appBarOpacity) {
      setState(() {
        _appBarOpacity = newOpacity;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _initializeTeam() {
    try {
      final args = Get.arguments as Map<String, dynamic>?;
      if (args != null) {
        _team = args['team'] as UserTeam?;
        // League ID no longer needed
        _loadTeamData();
        _initializePointAnalysisData();
      } else {
        ToastService.showError('No team data provided.');
        _navigateBackToTeamManagement();
      }
    } catch (e) {
      // ToastService.showError('Failed to load team data. Please try again.');
      _navigateBackToTeamManagement();
    }
  }

  void _initializePointAnalysisData() {
    // Initialize sample data for point analysis
    _weeklyData = FantasyPointAnalysisProvider.generateSampleWeeklyData();
    _pointSources = FantasyPointAnalysisProvider.generateSamplePointSources();
    _dataSources = FantasyPointAnalysisProvider.generateSampleDataSources();
  }

  Future<PremierLeaguePlayer?> _fetchPlayerWithStats(String playerId) async {
    try {
      // Basic details first
      final player = await _premierLeagueService.getPlayerDetails(playerId);

      // Then scoring stats
      final stats = await _scoringService.getPlayerStatistics(playerId);
      final fantasy = stats['fantasy'] as Map<String, dynamic>?;
      final total = (fantasy?['pointsTotal'] as num?)?.toInt();

      if (total != null) {
        return PremierLeaguePlayer(
          id: player.id,
          name: player.name,
          position: player.position,
          teamId: player.teamId,
          teamName: player.teamName,
          teamShortName: player.teamShortName,
          nationality: player.nationality,
          age: player.age,
          price: player.price,
          points: player.points,
          imageUrl: player.imageUrl,
          photoUrl: player.photoUrl,
          stats: player.stats,
          isInjured: player.isInjured,
          injuryStatus: player.injuryStatus,
          form: player.form,
          totalPoints: total,
        );
      }
      return player;
    } catch (e) {
      debugPrint('Error loading player $playerId: $e');
      // Try at least the base details as a fallback
      try {
        return await _premierLeagueService.getPlayerDetails(playerId);
      } catch (fallback) {
        debugPrint('Fallback failed for $playerId: $fallback');
        return null;
      }
    }
  }

  Future<void> _loadTeamData() async {
    try {
      if (_team == null) {
        setState(() => _isLoading = false);
        return;
      }

      // Load selected & substitutes in parallel
      final selectedFutures = _team!.selectedPlayers.map(_fetchPlayerWithStats);
      final subsFutures = _team!.substitutes.map(_fetchPlayerWithStats);

      final selectedPlayers = (await Future.wait(
        selectedFutures,
      )).whereType<PremierLeaguePlayer>().toList();

      final substitutes = (await Future.wait(
        subsFutures,
      )).whereType<PremierLeaguePlayer>().toList();

      final teamStats = _calculateTeamStats(selectedPlayers, substitutes);

      if (!mounted) return;
      setState(() {
        _selectedPlayers = selectedPlayers;
        _substitutes = substitutes;
        _teamStats = teamStats;
        _isLoading = false;
      });
      _animationController.forward();
    } catch (e) {
      debugPrint('Error loading team data: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      ToastService.showError('Could not load team data. Please try again.');
    }
  }

  Map<String, dynamic> _calculateTeamStats(
    List<PremierLeaguePlayer> selectedPlayers,
    List<PremierLeaguePlayer> substitutes,
  ) {
    final allPlayers = [...selectedPlayers, ...substitutes];

    final totalFantasyPoints = allPlayers.fold<int>(
      0,
      (sum, p) => sum + p.totalPoints,
    );

    final averagePoints = allPlayers.isNotEmpty
        ? totalFantasyPoints / allPlayers.length
        : 0.0;

    final sorted = List<PremierLeaguePlayer>.from(allPlayers)
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    final topPerformers = sorted.take(3).toList();

    return {
      'totalFantasyPoints': totalFantasyPoints,
      'averagePoints': averagePoints,
      'topPerformers': topPerformers,
      'totalPlayers': allPlayers.length,
      'selectedPlayersCount': selectedPlayers.length,
      'substitutesCount': substitutes.length,
    };
  }

  @override
  Widget build(BuildContext context) {
    // While arguments resolve, keep a spinner
    if (_team == null && _isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                _buildSliverAppBar(),
                SliverToBoxAdapter(
                  child: FadeTransition(
                    opacity: _fadeIn,
                    child: DefaultTabController(
                      length: 5,
                      child: Column(
                        children: [
                          // Overview Cards
                          Padding(
                            padding: Responsive.responsivePadding(context),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: Responsive.maxContentWidth(context),
                                ),
                                child: _buildOverviewCards(),
                              ),
                            ),
                          ),
                          // Tab Bar (constrained to responsive width)
                          Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: Responsive.maxContentWidth(context),
                              ),
                              child: Padding(
                                padding: Responsive.responsivePadding(context),
                                child: Container(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimary,
                                  child: TabBar(
                                    isScrollable: true,
                                    labelColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    unselectedLabelColor: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    indicatorColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    indicatorWeight: 3,
                                    tabs: const [
                                      Tab(text: 'Overview'),
                                      Tab(text: 'Weekly Trends'),
                                      Tab(text: 'Point Sources'),
                                      Tab(text: 'Distribution'),
                                      Tab(text: 'Data Sources'),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Tab Views
                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 600
                                : Responsive.isTablet(context)
                                ? 700
                                : 800,
                            child: TabBarView(
                              children: [
                                _buildOverviewTab(),
                                WeeklyTrendsTab(weeklyData: _weeklyData),
                                PointSourcesTab(pointSources: _pointSources),
                                DistributionTab(pointSources: _pointSources),
                                DataSourcesTab(dataSources: _dataSources),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildOverviewCards() {
    final totalPoints = FantasyPointAnalysisProvider.calculateTotalPoints(
      _weeklyData,
    );
    final avgPoints = FantasyPointAnalysisProvider.calculateAverageWeeklyPoints(
      _weeklyData,
    );
    final bestWeek = FantasyPointAnalysisProvider.getBestWeek(_weeklyData);
    final worstWeek = FantasyPointAnalysisProvider.getWorstWeek(_weeklyData);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OverviewCard(
                title: 'Total Points',
                value: totalPoints.toStringAsFixed(0),
                subtitle: 'Season total',
                icon: Icons.emoji_events,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
            Expanded(
              child: OverviewCard(
                title: 'Weekly Average',
                value: avgPoints.toStringAsFixed(1),
                subtitle: 'Points per week',
                icon: Icons.trending_up,
                color: Colors.green,
              ),
            ),
          ],
        ),
        SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
        Row(
          children: [
            Expanded(
              child: OverviewCard(
                title: 'Best Week',
                value: bestWeek?.totalPoints.toStringAsFixed(0) ?? '0',
                subtitle: 'Week ${bestWeek?.week ?? 0}',
                icon: Icons.star,
                color: Colors.orange,
              ),
            ),
            SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
            Expanded(
              child: OverviewCard(
                title: 'Worst Week',
                value: worstWeek?.totalPoints.toStringAsFixed(0) ?? '0',
                subtitle: 'Week ${worstWeek?.week ?? 0}',
                icon: Icons.trending_down,
                color: Colors.red,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: Responsive.responsivePadding(context),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTeamOverview(),
              SizedBox(height: Responsive.responsiveSpacing(context) * 3),
              _buildTopPerformers(),
              SizedBox(height: Responsive.responsiveSpacing(context) * 3),
              _buildPlayerList('Starting XI', _selectedPlayers),
              SizedBox(height: Responsive.responsiveSpacing(context) * 3),
              _buildPlayerList('Substitutes', _substitutes),
            ],
          ),
        ),
      ),
    );
  }

  // === Redesigned Header to avoid text overlap and shrink the points box ===
  Widget _buildSliverAppBar() {
    final teamName = _team?.teamName ?? 'Team';
    final points = (_teamStats?['totalFantasyPoints'] ?? 0) as int;
    final totalPlayers = (_teamStats?['totalPlayers'] ?? 0) as int;

    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      toolbarHeight: 72,
      title: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _appBarOpacity > 0.5 ? 1.0 : 0.0,
        child: IgnorePointer(
          ignoring: _appBarOpacity < 0.5,
          child: MainAppBar(
            titleWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    teamName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 18,
                        desktop: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _PointsChip(points: points),
              ],
            ),
            showProfile: true,
            showLeading: true,
            showLogo: false,
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryColor.withOpacity(0.85),
                    AppTheme.accentColor.withOpacity(0.65),
                  ],
                ),
              ),
            ),
            // Subtle relevant watermark
            Positioned(
              top: 24,
              right: 16,
              child: Icon(
                Icons.sports_soccer,
                size: 72,
                color: Theme.of(context).colorScheme.surface.withOpacity(0.12),
              ),
            ),
            // Small info pills — low profile so nothing overlaps
            Positioned(
              left: 16,
              right: 16,
              bottom: 56,
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _InfoPill(
                    icon: Icons.groups_2,
                    label: '$totalPlayers Players',
                  ),
                  const _InfoPill(
                    icon: Icons.leaderboard_outlined,
                    label: 'Season Stats',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamOverview() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sports_soccer,
                  color: AppTheme.primaryColor,
                  size: Responsive.responsiveIconSize(context) + 4,
                ),
                SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
                Text(
                  'Team Statistics',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 20,
                      tablet: 22,
                      desktop: 24,
                    ),
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.responsiveSpacing(context) * 2),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Total Points',
                    value: '${_teamStats?['totalFantasyPoints'] ?? 0}',
                    icon: Icons.emoji_events_outlined,
                    color: AppTheme.accentColor,
                  ),
                ),
                Container(
                  height: 85,
                  width: 2,
                  color: Colors.grey[300],
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Average Points',
                    value:
                        '${(_teamStats?['averagePoints'] ?? 0.0).toStringAsFixed(1)}',
                    icon: Icons.trending_up,
                    color: AppTheme.primaryColor,
                  ),
                ),
                Container(
                  height: 85,
                  width: 2,
                  color: Colors.grey[300],
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                Expanded(
                  child: _buildStatCard(
                    context,
                    title: 'Players',
                    value: '${_teamStats?['totalPlayers'] ?? 0}',
                    icon: Icons.groups_2,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: Responsive.responsiveIconSize(context) + 4,
        ),
        SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 20,
              tablet: 22,
              desktop: 24,
            ),
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: Responsive.responsiveSpacing(context) * 0.75),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 13,
              tablet: 14,
              desktop: 15,
            ),
            color: Colors.grey[600],
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTopPerformers() {
    final topPerformers =
        _teamStats?['topPerformers'] as List<PremierLeaguePlayer>? ?? [];

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.emoji_events,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Top Performers',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (topPerformers.isNotEmpty) ...[
              ...topPerformers.asMap().entries.map((entry) {
                final index = entry.key;
                final player = entry.value;
                return _buildTopPerformerTile(index + 1, player);
              }),
            ] else ...[
              Text(
                'No players with points yet',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopPerformerTile(int position, PremierLeaguePlayer player) {
    final colors = [Colors.amber, Colors.grey, Colors.brown];
    final color = position <= 3 ? colors[position - 1] : Colors.grey;

    return Builder(
      builder: (context) => Container(
        margin: EdgeInsets.only(bottom: Responsive.responsiveSpacing(context)),
        padding: EdgeInsets.all(Responsive.responsiveSpacing(context) * 1.5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: Responsive.isMobile(context) ? 32 : 36,
              height: Responsive.isMobile(context) ? 32 : 36,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Center(
                child: Text(
                  '$position',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.surface,
                    fontWeight: FontWeight.bold,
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
            SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      color: Colors.grey[800],
                    ),
                  ),
                  Text(
                    '${player.teamShortName} • ${player.position}',
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.responsiveSpacing(context) * 1.5,
                vertical: Responsive.responsiveSpacing(context) * 0.75,
              ),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${player.totalPoints} pts',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerList(String title, List<PremierLeaguePlayer> players) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.people,
                  color: AppTheme.primaryColor,
                  size: Responsive.responsiveIconSize(context) + 4,
                ),
                SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 20,
                      tablet: 22,
                      desktop: 24,
                    ),
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.responsiveSpacing(context) * 2),
            if (players.isNotEmpty) ...[
              ...players.map((p) => _buildPlayerTile(p)),
            ] else ...[
              Builder(
                builder: (context) => Text(
                  'No players in $title',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 16,
                      tablet: 17,
                      desktop: 18,
                    ),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerTile(PremierLeaguePlayer player) {
    final colors = {
      'GK': Colors.blue,
      'DEF': Colors.green,
      'MID': Colors.orange,
      'FWD': Colors.red,
    };

    final color = colors[player.position] ?? Colors.grey;

    return Builder(
      builder: (context) => Container(
        margin: EdgeInsets.only(bottom: Responsive.responsiveSpacing(context)),
        padding: EdgeInsets.all(Responsive.responsiveSpacing(context) * 1.5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: Responsive.isMobile(context) ? 40 : 44,
              height: Responsive.isMobile(context) ? 40 : 44,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  player.position,
                  style: GoogleFonts.poppins(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      color: Colors.grey[800],
                    ),
                  ),
                  Text(
                    player.teamShortName,
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.responsiveSpacing(context) * 1.5,
                vertical: Responsive.responsiveSpacing(context) * 0.75,
              ),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${player.totalPoints} pts',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// === Tiny helper widgets used by the header ===

class _PointsChip extends StatelessWidget {
  final int points;
  const _PointsChip({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.responsiveSpacing(context) * 1.25,
        vertical: Responsive.responsiveSpacing(context) * 0.75,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.emoji_events_outlined,
            size: Responsive.responsiveIconSize(context) * 0.8,
            color: Colors.white,
          ),
          SizedBox(width: Responsive.responsiveSpacing(context) * 0.75),
          Text(
            '$points',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.responsiveSpacing(context) * 1.25,
        vertical: Responsive.responsiveSpacing(context) * 0.75,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: Responsive.responsiveIconSize(context) * 0.8,
            color: Colors.white.withOpacity(0.95),
          ),
          SizedBox(width: Responsive.responsiveSpacing(context) * 0.75),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white.withOpacity(0.95),
              fontWeight: FontWeight.w600,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
