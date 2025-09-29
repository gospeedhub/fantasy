import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_team_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';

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

  Map<String, dynamic>? _teamStats;
  List<PremierLeaguePlayer> _teamPlayers = [];
  bool _isLoadingStats = true;
  bool _isLoadingPlayers = true;
  PremierLeagueTeam? _team;
  Map<String, dynamic> _dataSourceInfo = {};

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

      final args = Get.arguments;
      if (args is PremierLeagueTeam) {
        _team = args;
        _loadTeamData();
      } else {
        Get.snackbar('Error', 'No team data provided');
        Get.back();
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to load team data: $e');
      Get.back();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadTeamData() async {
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
      });
      _animationController.forward();

      // Show data source info
      final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      Get.snackbar(
        'Team Data Loaded',
        'Loaded ${players.length} players from $dataSource',
        backgroundColor: Theme.of(context).colorScheme.primary,
        colorText: Theme.of(context).colorScheme.onPrimary,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      print('Error loading team data: $e');
      setState(() {
        _isLoadingStats = false;
        _isLoadingPlayers = false;
      });
      Get.snackbar(
        'Error',
        'Failed to load team data: $e',
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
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

      // Test the navigation
      final result = Get.toNamed('/player-details', arguments: player);
      print('Navigation result: $result');
    } catch (e) {
      print('Error navigating to player details: $e');
      print('Stack trace: ${StackTrace.current}');
      Get.snackbar('Error', 'Failed to navigate to player details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_team == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _slideAnimation,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTeamInfo(),
                    const SizedBox(height: 24),
                    _buildTeamStats(),
                    const SizedBox(height: 24),
                    _buildTeamPlayers(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: AppTheme.primaryColor,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          _team?.name ?? '',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            shadows: const [
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 3,
                color: Colors.black54,
              ),
            ],
          ),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(
                  int.parse('0xFF${_team?.primaryColor.replaceAll('#', '')}'),
                ),
                Color(
                  int.parse('0xFF${_team?.secondaryColor.replaceAll('#', '')}'),
                ),
              ],
            ),
          ),
          child: Stack(
            children: [
              // Background Pattern
              Positioned.fill(
                child: CustomPaint(
                  painter: _TeamPatternPainter(
                    primaryColor: Color(
                      int.parse(
                        '0xFF${_team?.primaryColor.replaceAll('#', '')}',
                      ),
                    ),
                    secondaryColor: Color(
                      int.parse(
                        '0xFF${_team?.secondaryColor.replaceAll('#', '')}',
                      ),
                    ),
                  ),
                ),
              ),
              // Team Logo
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  child: Image.network(
                    _team?.fullLogoUrl ?? '',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(40),
                        ),
                        child: Icon(
                          Icons.sports_soccer,
                          size: 40,
                          color: AppTheme.primaryColor,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamInfo() {
    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withValues(alpha: 0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Team Information',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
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
                        color: Theme.of(context).colorScheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  )
                : Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w500,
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
            ? Colors.grey[800]?.withValues(alpha: 0.3)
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
            ? Colors.grey[800]?.withValues(alpha: 0.3)
            : null,
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('Failed to load team statistics')),
        ),
      );
    }

    // Ensure all required stats keys exist with default values
    final stats = {
      'position': _teamStats!['position'] ?? _teamStats!['teamId'] ?? 0,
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

    return Card(
      elevation: 4,
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]?.withValues(alpha: 0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Season Statistics',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Position',
                    '${stats['position']}',
                    Icons.emoji_events,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Points',
                    '${stats['points']}',
                    Icons.star,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Games',
                    '${stats['gamesPlayed']}',
                    Icons.sports_soccer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Wins',
                    '${stats['wins']}',
                    Icons.check_circle,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Draws',
                    '${stats['draws']}',
                    Icons.remove_circle,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Losses',
                    '${stats['losses']}',
                    Icons.cancel,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Goals For',
                    '${stats['goalsFor']}',
                    Icons.sports_soccer,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Goals Against',
                    '${stats['goalsAgainst']}',
                    Icons.block,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(width: 12),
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
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Win Rate',
                    '${stats['winRate']}%',
                    Icons.trending_up,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Goals/Game',
                    '${stats['goalsPerGame']}',
                    Icons.sports_soccer,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Conceded/Game',
                    '${stats['goalsConcededPerGame']}',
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
  }) {
    return Container(
      height: 120, // Fixed height for consistency
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[600]!
              : Colors.grey[200]!,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color ?? AppTheme.primaryColor, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color ?? AppTheme.primaryColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamPlayers() {
    if (_isLoadingPlayers) {
      return Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withValues(alpha: 0.3)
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
            ? Colors.grey[800]?.withValues(alpha: 0.3)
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
          ? Colors.grey[800]?.withValues(alpha: 0.3)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Team Players',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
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
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[600]!
              : Colors.grey[200]!,
        ),
      ),
      child: Row(
        children: [
          // Player Avatar
          Container(
            width: 42, // Reduced from 45 to 42
            height: 42, // Reduced from 45 to 42
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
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
                    fontSize: 15, // Reduced from 16 to 15
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3), // Reduced from 4 to 3
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ), // Reduced from 6,3 to 5,2
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(
                          8,
                        ), // Reduced from 10 to 8
                      ),
                      child: Text(
                        player.position,
                        style: GoogleFonts.poppins(
                          fontSize: 10, // Reduced from 11 to 10
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5), // Reduced from 6 to 5
                    Expanded(
                      child: Text(
                        player.nationality,
                        style: GoogleFonts.poppins(
                          fontSize: 10, // Reduced from 11 to 10
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[400]
                              : Colors.grey[600],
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
                  fontSize: 16, // Reduced from 18 to 16
                  color: Colors.blue,
                ),
              ),
              Text(
                'Goals',
                style: GoogleFonts.poppins(
                  fontSize: 10, // Reduced from 11 to 10
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(width: 10), // Reduced from 12 to 10
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${player.stats['assists'] ?? 0}',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 16, // Reduced from 18 to 16
                  color: Colors.green,
                ),
              ),
              Text(
                'Assists',
                style: GoogleFonts.poppins(
                  fontSize: 10, // Reduced from 11 to 10
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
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
      ..color = primaryColor.withValues(alpha: 0.3)
      ..strokeWidth = 2;

    // Draw diagonal lines pattern
    for (int i = 0; i < size.width + size.height; i += 20) {
      canvas.drawLine(Offset(i.toDouble(), 0), Offset(0, i.toDouble()), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
