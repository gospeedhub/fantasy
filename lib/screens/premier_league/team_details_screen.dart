import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_team_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';
import '../../widgets/skeletons/team_details_skeleton.dart';
import '../../routes/app_router.dart';

class TeamDetailsScreen extends StatefulWidget {
  const TeamDetailsScreen({super.key});

  @override
  State<TeamDetailsScreen> createState() => _TeamDetailsScreenState();
}

class _TeamDetailsScreenState extends State<TeamDetailsScreen>
    with TickerProviderStateMixin {
  final EnhancedPremierLeagueService _service = EnhancedPremierLeagueService();
  late AnimationController _animationController;
  late Animation<double> _slideAnimation;
  final ScrollController _scrollController = ScrollController();
  double _appBarOpacity = 0.0;

  Map<String, dynamic>? _teamStats;
  List<PremierLeaguePlayer> _teamPlayers = [];
  PremierLeagueTeam? _team;
  bool _isLoadingStats = true;
  bool _isLoadingPlayers = true;
  bool _isSlowConnection = false;
  Timer? _slowConnectionTimer;
  Map<String, dynamic> _dataSourceInfo = {};

  void _navigateBackToTeams() {
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Get.back();
      return;
    }
    Get.offAllNamed(AppRoutes.premierLeagueTeams);
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _scrollController.addListener(() {
      final double offset = _scrollController.offset;
      final double expandedHeight = Responsive.isMobile(context)
          ? 250.0
          : (Responsive.isTablet(context) ? 320.0 : 380.0);
      final double collapseThreshold = expandedHeight - kToolbarHeight - 20;

      double newOpacity = 0.0;
      if (offset > collapseThreshold) {
        newOpacity = ((offset - collapseThreshold) / 20).clamp(0.0, 1.0);
      }

      if (newOpacity != _appBarOpacity) {
        setState(() {
          _appBarOpacity = newOpacity;
        });
      }
    });

    _initializeTeam();
  }

  void _initializeTeam() async {
    try {
      // Initialize API-Football configuration
      await ApiFootballConfigService.initialize();

      // Initialize enhanced service
      await EnhancedPremierLeagueService.initialize();

      // Get data source info
      _dataSourceInfo = ApiFootballConfigService.getConfigInfo();
      // Data source info stored for future use if needed

      final args = Get.arguments;
      if (args is PremierLeagueTeam) {
        _team = args;
        _loadTeamData();
      } else if (args is Map && args['teamId'] != null) {
        final teamId = args['teamId'].toString();
        _team = await _service.getTeamById(teamId);
        _loadTeamData();
      } else {
        _navigateBackToTeams();
      }
    } catch (e) {
      _navigateBackToTeams();
    }
  }

  @override
  void dispose() {
    _slowConnectionTimer?.cancel();
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTeamData() async {
    // Start a timer to detect slow connections (10 seconds)
    _slowConnectionTimer?.cancel();
    _slowConnectionTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && (_isLoadingStats || _isLoadingPlayers)) {
        setState(() {
          _isSlowConnection = true;
        });
      }
    });

    try {
      print('Loading team data for team ID: ${_team!.id}');
      print('Using data source: ${_dataSourceInfo['dataSource']}');

      final stats = await _service.getTeamStats(_team!.id);
      print('Team stats loaded: $stats');
      final players = await _service.getTeamPlayers(_team!.id);
      print('Team players loaded: ${players.length} players');

      if (players.isNotEmpty) {
        print('First player: ${players[0].name}');
        print('First player stats: ${players[0].stats}');
      }

      setState(() {
        _teamStats = stats;
        _teamPlayers = players;
        _isLoadingStats = false;
        _isLoadingPlayers = false;
        _isSlowConnection = false;
      });
      _slowConnectionTimer?.cancel();
      _animationController.forward();

      // Show data source info
      // final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      // Get.snackbar(
      //   'Team Data Loaded',
      //   'Loaded ${players.length} players from $dataSource',
      //   backgroundColor: Theme.of(context).colorScheme.primary,
      //   colorText: Theme.of(context).colorScheme.onPrimary,
      //   duration: const Duration(seconds: 2),
      // );
    } catch (e) {
      print('Error loading team data: $e');
      setState(() {
        _isLoadingStats = false;
        _isLoadingPlayers = false;
        _isSlowConnection = false;
      });
      _slowConnectionTimer?.cancel();
      // Get.snackbar(
      //   'Error',
      //   'Failed to load team data: $e',
      //   backgroundColor: Theme.of(context).colorScheme.error,
      //   colorText: Theme.of(context).colorScheme.onError,
      // );
    }
  }

  void _navigateToPlayerDetails(PremierLeaguePlayer player) {
    try {
      print('TeamDetailsScreen: _navigateToPlayerDetails called');
      print(
        'Navigating to player details for: ${player.name} (ID: ${player.id})',
      );
      print('Player stats: ${player.stats}');
      print('Player object type: ${player.runtimeType}');
      print('Player ID type: ${player.id.runtimeType}');

      // Pass both player and team for immediate branding
      final result = Get.toNamed(
        '/player-details',
        arguments: {'player': player, 'team': _team},
      );
      print('Navigation result: $result');
    } catch (e) {
      print('Error navigating to player details: $e');
      print('Stack trace: ${StackTrace.current}');
      // Get.snackbar('Error', 'Failed to navigate to player details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_team == null) {
      return Stack(
        children: [
          const TeamDetailsSkeleton(),
          if (_isSlowConnection)
            Positioned(
              bottom: 50,
              left: 0,
              right: 0,
              child: Responsive.centeredContainer(
                context: context,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    'Taking longer than normal to load info...',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ).animate().fadeIn().slideY(begin: 0.1, end: 0),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _slideAnimation,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.maxContentWidth(context),
                  ),
                  child: Padding(
                    padding: Responsive.responsivePadding(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTeamInfo(),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 24.0
                              : Responsive.isTablet(context)
                              ? 32.0
                              : 40.0,
                        ),
                        _buildTeamStats(),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 24.0
                              : Responsive.isTablet(context)
                              ? 32.0
                              : 40.0,
                        ),
                        _buildTeamPlayers(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    // Fetch team colors with defaults
    final hexPrimary = _team?.primaryColor.replaceAll('#', '') ?? '1e40af';
    final hexSecondary = _team?.secondaryColor.replaceAll('#', '') ?? 'ffffff';
    final Color primaryColor = Color(int.parse('0xFF$hexPrimary'));
    final Color secondaryColor = Color(int.parse('0xFF$hexSecondary'));

    final expandedHeight = Responsive.isMobile(context)
        ? 250.0
        : (Responsive.isTablet(context) ? 320.0 : 380.0);

    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      toolbarHeight: 72,
      centerTitle: true,
      title: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _appBarOpacity > 0.5 ? 1.0 : 0.0,
        child: IgnorePointer(
          ignoring: _appBarOpacity < 0.5,
          child: MainAppBar(
            title: _team?.name,
            showProfile: true,
            showLeading: true,
              showBackWhenNoStack: true,
              fallbackBackRoute: AppRoutes.premierLeagueTeams,
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: Opacity(
          opacity: (1.0 - _appBarOpacity * 1.5).clamp(0.0, 1.0),
          child: Text(
            _team?.name ?? '',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 18,
                tablet: 20,
                desktop: 22,
              ),
              shadows: const [
                Shadow(
                  offset: Offset(0, 1),
                  blurRadius: 3,
                  color: Colors.black54,
                ),
              ],
            ),
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Vibrant Team Colors Gradient Background
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [primaryColor, secondaryColor.withOpacity(0.7)],
                ),
              ),
            ),

            // Subtle Background Pattern (marks/dots)
            Positioned.fill(
              child: Opacity(
                opacity: 0.2,
                child: CustomPaint(
                  painter: _TeamPatternPainter(
                    primaryColor: primaryColor,
                    secondaryColor: secondaryColor,
                  ),
                ),
              ),
            ),

            // Main Logo - Centered and Hero'd
            Center(
              child: Opacity(
                opacity: (1.0 - _appBarOpacity * 1.2).clamp(0.0, 1.0),
                child: Container(
                  margin: EdgeInsets.only(
                    bottom: 40,
                    top: MediaQuery.of(context).padding.top + 20,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: Responsive.isMobile(context) ? 140 : 180,
                    maxHeight: Responsive.isMobile(context) ? 140 : 180,
                  ),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Hero(
                    tag: 'team_logo_${_team?.id}',
                    child: Image.network(
                      _team?.logoUrl ?? '',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.shield,
                        size: 80,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Shadow Fade for text readability
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.3),
                    Colors.black.withOpacity(0.6),
                  ],
                  stops: const [0.5, 0.8, 1.0],
                ),
              ),
            ),

            // Floating Back Button
            Positioned(
              top: MediaQuery.of(context).padding.top + 10,
              left: 10,
              child: Opacity(
                opacity: (1.0 - _appBarOpacity * 2).clamp(0.0, 1.0),
                child: IgnorePointer(
                  ignoring: _appBarOpacity > 0.5,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: _navigateBackToTeams,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamInfo() {
    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Team Information',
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
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            _buildInfoRow('Full Name', _team?.fullName ?? ''),
            _buildInfoRow('City', _team?.city ?? ''),
            _buildInfoRow('Stadium', _team?.stadium ?? ''),
            _buildInfoRow('Founded', _team?.founded ?? ''),
            _buildInfoRow('Manager', _team?.manager ?? ''),
            _buildInfoRow('Website', _team?.website ?? '', isLink: true),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isLink = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: Responsive.isMobile(context)
                ? 80.0
                : Responsive.isTablet(context)
                ? 100.0
                : 120.0,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          Expanded(
            child: isLink
                ? GestureDetector(
                    onTap: () {
                      // Handle website link
                    },
                    child: Text(
                      value,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                        color: Theme.of(context).colorScheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  )
                : Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w500,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamStats() {
    if (_isLoadingStats) {
      return Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withOpacity(0.3)
            : null,
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_teamStats == null) {
      return Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withOpacity(0.3)
            : null,
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('Failed to load team statistics')),
        ),
      );
    }

    // Ensure all required stats keys exist with default values
    final stats = {
      'position':
          _teamStats!['position'] ?? _teamStats!['leaguePosition'] ?? 0,
      'points': _teamStats!['points'] ?? 0,
      'gamesPlayed': _teamStats!['gamesPlayed'] ?? _teamStats!['played'] ?? 0,
      'wins': _teamStats!['wins'] ?? _teamStats!['won'] ?? 0,
      'draws': _teamStats!['draws'] ?? _teamStats!['drawn'] ?? 0,
      'losses': _teamStats!['losses'] ?? _teamStats!['lost'] ?? 0,
      'goalsFor': _teamStats!['goalsFor'] ?? _teamStats!['gf'] ?? 0,
      'goalsAgainst': _teamStats!['goalsAgainst'] ?? _teamStats!['ga'] ?? 0,
      'goalDifference': _teamStats!['goalDifference'] ?? _teamStats!['gd'] ?? 0,
      'winRate': _teamStats!['winRate'] ?? 0.0,
      'goalsPerGame': _teamStats!['goalsPerGame'] ?? 0.0,
      'goalsConcededPerGame': _teamStats!['goalsConcededPerGame'] ?? 0.0,
    };

    final int gamesPlayed = (stats['gamesPlayed'] as num).toInt();
    final int wins = (stats['wins'] as num).toInt();
    final int draws = (stats['draws'] as num).toInt();
    final int losses = (stats['losses'] as num).toInt();
    final int goalsFor = (stats['goalsFor'] as num).toInt();
    final int goalsAgainst = (stats['goalsAgainst'] as num).toInt();

    final double computedWinRate = gamesPlayed > 0
        ? (wins / gamesPlayed) * 100
        : 0.0;
    final double computedGoalsPerGame = gamesPlayed > 0
        ? goalsFor / gamesPlayed
        : 0.0;
    final double computedConcededPerGame = gamesPlayed > 0
        ? goalsAgainst / gamesPlayed
        : 0.0;

    final double winRate =
        ((_teamStats?['winRate'] as num?)?.toDouble() ?? computedWinRate)
            .clamp(0.0, 100.0);
    final double goalsPerGame =
        (_teamStats?['goalsPerGame'] as num?)?.toDouble() ??
        computedGoalsPerGame;
    final double goalsConcededPerGame =
        (_teamStats?['goalsConcededPerGame'] as num?)?.toDouble() ??
        computedConcededPerGame;

    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Season Statistics',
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
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            _buildStatsSectionLabel('Overview'),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Position',
                    '${stats['position']}',
                    Icons.emoji_events,
                    valueSizeMultiplier: 1.2,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Points',
                    '${stats['points']}',
                    Icons.star,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Games',
                    '$gamesPlayed',
                    Icons.sports_soccer,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            _buildStatsSectionLabel('Results'),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Wins',
                    '$wins',
                    Icons.check_circle,
                    color: Colors.green,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Draws',
                    '$draws',
                    Icons.remove_circle,
                    color: Colors.orange,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Losses',
                    '$losses',
                    Icons.cancel,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildResultsRatioBar(
              wins: wins,
              draws: draws,
              losses: losses,
              total: gamesPlayed,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            _buildStatsSectionLabel('Goals'),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Goals For',
                    '$goalsFor',
                    Icons.sports_soccer,
                    color: Colors.blue,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Goals Against',
                    '$goalsAgainst',
                    Icons.block,
                    color: Colors.red,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Goal Diff',
                    (stats['goalDifference'] as int) > 0
                        ? '+${stats['goalDifference']}'
                        : '${stats['goalDifference']}',
                    Icons.trending_up,
                    color: (stats['goalDifference'] as int) > 0
                        ? Colors.green
                        : Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatsSectionLabel('Averages'),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Win Rate',
                    '${winRate.toStringAsFixed(1)}%',
                    Icons.trending_up,
                    color: Colors.green,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Goals/Game',
                    goalsPerGame.toStringAsFixed(1),
                    Icons.sports_soccer,
                    color: Colors.blue,
                  ),
                ),
                _buildStatColumnDivider(),
                Expanded(
                  child: _buildStatCard(
                    'Conceded/Game',
                    goalsConcededPerGame.toStringAsFixed(1),
                    Icons.shield,
                    color: Colors.orange,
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
    String label,
    String value,
    IconData icon, {
    Color? color,
    double valueSizeMultiplier = 1.0,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: color ?? Theme.of(context).colorScheme.onSurface,
            size: Responsive.isMobile(context)
                ? 22.0
                : Responsive.isTablet(context)
                ? 26.0
                : 30.0,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize:
                  Responsive.responsiveFontSize(
                    context,
                    mobile: 20,
                    tablet: 22,
                    desktop: 24,
                  ) *
                  valueSizeMultiplier,
              fontWeight: FontWeight.bold,
              color: color ?? Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumnDivider() {
    return Container(
      width: 1,
      height: Responsive.isMobile(context)
          ? 84.0
          : Responsive.isTablet(context)
          ? 92.0
          : 100.0,
      margin: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
    );
  }

  Widget _buildStatsSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: Responsive.responsiveFontSize(
            context,
            mobile: 12,
            tablet: 13,
            desktop: 14,
          ),
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildResultsRatioBar({
    required int wins,
    required int draws,
    required int losses,
    required int total,
  }) {
    final Color neutral = Theme.of(context).colorScheme.outline.withOpacity(0.25);

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 8,
        child: Row(
          children: [
            Expanded(
              flex: total > 0 ? wins : 1,
              child: Container(color: total > 0 ? Colors.green : neutral),
            ),
            Expanded(
              flex: total > 0 ? draws : 1,
              child: Container(color: total > 0 ? Colors.orange : neutral),
            ),
            Expanded(
              flex: total > 0 ? losses : 1,
              child: Container(color: total > 0 ? Colors.red : neutral),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamPlayers() {
    if (_isLoadingPlayers) {
      return Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withOpacity(0.3)
            : null,
        child: const Padding(
          padding: EdgeInsets.all(20),
          // child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_teamPlayers.isEmpty) {
      return Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withOpacity(0.3)
            : null,
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('No players available')),
        ),
      );
    }

    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withOpacity(0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Team Players',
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
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _teamPlayers.length,
              itemBuilder: (context, index) {
                final player = _teamPlayers[index];
                return GestureDetector(
                  onTap: () => _navigateToPlayerDetails(player),
                  child: _PlayerListItem(player: player),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerListItem extends StatelessWidget {
  final PremierLeaguePlayer player;

  const _PlayerListItem({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10), // Reduced from 12 to 10
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Row(
        children: [
          // Player Avatar
          Container(
            width: 42, // Reduced from 45 to 42
            height: 42, // Reduced from 45 to 42
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(
                Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.12,
              ),
              borderRadius: BorderRadius.circular(21), // Adjusted for new size
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: player.fullPhotoUrl.isNotEmpty
                  ? Image.network(
                      player.fullPhotoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.person,
                          color: AppTheme.primaryColor,
                          size: 20, // Reduced from 22 to 20
                        );
                      },
                    )
                  : Icon(
                      Icons.person,
                      color: AppTheme.primaryColor,
                      size: 20, // Reduced from 22 to 20
                    ),
            ),
          ),
          const SizedBox(width: 10), // Reduced from 12 to 10
          // Player Info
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
                      mobile: 15,
                      tablet: 16,
                      desktop: 17,
                    ),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 3.0
                      : Responsive.isTablet(context)
                      ? 4.0
                      : 6.0,
                ),
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: Responsive.isMobile(context)
                            ? 5.0
                            : Responsive.isTablet(context)
                            ? 6.0
                            : 8.0,
                        vertical: Responsive.isMobile(context)
                            ? 2.0
                            : Responsive.isTablet(context)
                            ? 3.0
                            : 4.0,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary
                            .withOpacity(
                              Theme.of(context).brightness == Brightness.dark
                                  ? 0.22
                                  : 0.12,
                            ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        player.position,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 10,
                            tablet: 11,
                            desktop: 12,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 5.0
                          : Responsive.isTablet(context)
                          ? 6.0
                          : 8.0,
                    ),
                    Expanded(
                      child: Text(
                        player.nationality,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 10,
                            tablet: 11,
                            desktop: 12,
                          ),
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Player Stats
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${player.stats['goals'] ?? 0}',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 18,
                    desktop: 20,
                  ),
                  color: Colors.blue,
                ),
              ),
              Text(
                'Goals',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 10,
                    tablet: 11,
                    desktop: 12,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 10.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${player.stats['assists'] ?? 0}',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 18,
                    desktop: 20,
                  ),
                  color: Colors.green,
                ),
              ),
              Text(
                'Assists',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 10,
                    tablet: 11,
                    desktop: 12,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TeamPatternPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;

  _TeamPatternPainter({
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = primaryColor.withOpacity(0.3)
      ..strokeWidth = 2;

    // Draw diagonal lines pattern
    for (int i = 0; i < size.width + size.height; i += 20) {
      canvas.drawLine(Offset(i.toDouble(), 0), Offset(0, i.toDouble()), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
