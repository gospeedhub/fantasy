import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_player_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';

class PlayerDetailsScreen extends StatefulWidget {
  const PlayerDetailsScreen({super.key});

  @override
  State<PlayerDetailsScreen> createState() => _PlayerDetailsScreenState();
}

class _PlayerDetailsScreenState extends State<PlayerDetailsScreen>
    with TickerProviderStateMixin {
  final EnhancedPremierLeagueService _service = EnhancedPremierLeagueService();
  late AnimationController _animationController;
  late Animation<double> _slideAnimation;

  PremierLeaguePlayer? _player;
  bool _isLoading = true;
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
    _initializePlayer();
  }

  void _initializePlayer() async {
    try {
      // Initialize API-Football configuration
      await ApiFootballConfigService.initialize();

      // Initialize enhanced service
      await EnhancedPremierLeagueService.initialize();

      // Get data source info
      _dataSourceInfo = ApiFootballConfigService.getConfigInfo();

      print('PlayerDetailsScreen: _initializePlayer called');
      final args = Get.arguments;
      print('PlayerDetailsScreen received arguments: $args');
      print('Arguments type: ${args.runtimeType}');
      print('Using data source: ${_dataSourceInfo['dataSource']}');

      if (args == null) {
        print('PlayerDetailsScreen: Arguments are null');
        Get.snackbar('Error', 'No player data provided');
        Get.back();
        return;
      }

      if (args is PremierLeaguePlayer) {
        print('Player data received: ${args.name} (ID: ${args.id})');
        print('Player stats: ${args.stats}');
        _player = args;
        _loadPlayerDetails();
      } else {
        print('Invalid arguments type: ${args.runtimeType}');
        print('Arguments content: $args');
        Get.snackbar('Error', 'No player data provided');
        Get.back();
      }
    } catch (e) {
      print('Error in _initializePlayer: $e');
      print('Stack trace: ${StackTrace.current}');
      Get.snackbar('Error', 'Failed to load player data: $e');
      Get.back();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadPlayerDetails() async {
    try {
      if (_player != null) {
        print('Loading detailed player data for ID: ${_player!.id}');
        print('Using data source: ${_dataSourceInfo['dataSource']}');

        final detailedPlayer = await _service.getPlayerDetails(_player!.id);
        print('Received detailed player data: ${detailedPlayer.name}');
        print('Detailed player stats: ${detailedPlayer.stats}');
        setState(() {
          _player = detailedPlayer;
          _isLoading = false;
        });
        _animationController.forward();

        // Show data source info
        final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
        Get.snackbar(
          'Player Data Loaded',
          'Loaded ${detailedPlayer.name} from $dataSource',
          backgroundColor: Theme.of(context).colorScheme.primary,
          colorText: Theme.of(context).colorScheme.onPrimary,
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      print('Error loading player details: $e');
      setState(() {
        _isLoading = false;
      });
      Get.snackbar(
        'Error',
        'Failed to load player details: $e',
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    try {
      print('PlayerDetailsScreen: build method called');
      print('PlayerDetailsScreen: _player is null: ${_player == null}');
      print('PlayerDetailsScreen: _isLoading: $_isLoading');

      if (_player == null) {
        print(
          'PlayerDetailsScreen: _player is null, showing loading indicator',
        );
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
                      _buildPlayerInfo(),
                      const SizedBox(height: 24),
                      _buildPlayerStats(),
                      const SizedBox(height: 24),
                      _buildDetailedStats(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } catch (e, stackTrace) {
      print('Error in PlayerDetailsScreen build method: $e');
      print('Stack trace: $stackTrace');

      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Player Details',
            style: GoogleFonts.poppins(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          backgroundColor: AppTheme.primaryColor,
          centerTitle: true,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Error loading player details',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Please try again later',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Get.back(),
                child: Text(
                  'Go Back',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildSliverAppBar() {
    try {
      print('PlayerDetailsScreen: _buildSliverAppBar called');
      print('PlayerDetailsScreen: _player?.name: ${_player?.name}');

      return SliverAppBar(
        expandedHeight: 250,
        pinned: true,
        backgroundColor: AppTheme.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: FlexibleSpaceBar(
          title: Text(
            _player?.name ?? 'Player Details',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              shadows: [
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
                  AppTheme.primaryColor,
                  AppTheme.primaryColor.withValues(alpha: 0.8),
                ],
              ),
            ),
            child: Stack(
              children: [
                // Background Pattern
                Positioned.fill(
                  child: CustomPaint(painter: _PlayerPatternPainter()),
                ),
                // Player Photo
                Center(
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(60),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(60),
                      child: _player?.fullPhotoUrl.isNotEmpty == true
                          ? Image.network(
                              _player!.fullPhotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.person,
                                  size: 60,
                                  color: AppTheme.primaryColor,
                                );
                              },
                            )
                          : Icon(
                              Icons.person,
                              size: 60,
                              color: AppTheme.primaryColor,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e, stackTrace) {
      print('Error in _buildSliverAppBar: $e');
      print('Stack trace: $stackTrace');

      return SliverAppBar(
        expandedHeight: 250,
        pinned: true,
        backgroundColor: AppTheme.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Player Details'),
      );
    }
  }

  Widget _buildPlayerInfo() {
    try {
      print('PlayerDetailsScreen: _buildPlayerInfo called');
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
                'Player Information',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(height: 16),
              _buildInfoRow('Name', _player?.name ?? ''),
              _buildInfoRow('Position', _player?.positionDisplay ?? ''),
              _buildInfoRow('Team', _player?.teamName ?? ''),
              _buildInfoRow('Nationality', _player?.nationality ?? ''),
              _buildInfoRow('Age', '${_player?.age ?? 0} years'),
              _buildInfoRow('Form', _player?.formDisplay ?? ''),
              _buildInfoRow('Points Value', '${_player?.points ?? 0} points'),
              _buildInfoRow(
                'Market Value',
                '\$${(_player?.price ?? 0).toStringAsFixed(1)}M',
              ),
            ],
          ),
        ),
      );
    } catch (e, stackTrace) {
      print('Error in _buildPlayerInfo: $e');
      print('Stack trace: $stackTrace');

      return Card(
        elevation: 4,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[800]?.withValues(alpha: 0.3)
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('Error loading player information')),
        ),
      );
    }
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          Expanded(
            child: Text(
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

  Widget _buildPlayerStats() {
    if (_isLoading) {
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

    final stats = _player?.stats ?? {};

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
                    'Appearances',
                    '${stats['appearances'] ?? 0}',
                    Icons.sports_soccer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Goals',
                    '${stats['goals'] ?? 0}',
                    Icons.sports_soccer,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Assists',
                    '${stats['assists'] ?? 0}',
                    Icons.assistant,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Minutes',
                    '${stats['minutesPlayed'] ?? 0}',
                    Icons.timer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Clean Sheets',
                    '${stats['cleanSheets'] ?? 0}',
                    Icons.shield,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Saves',
                    '${stats['saves'] ?? 0}',
                    Icons.save,
                    color: Colors.purple,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedStats() {
    if (_isLoading) {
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

    final stats = _player?.stats ?? {};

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
              'Detailed Statistics',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailedStatRow(
              'Shots on Target',
              '${stats['shotsOnTarget'] ?? 0}',
            ),
            _buildDetailedStatRow('Key Passes', '${stats['keyPasses'] ?? 0}'),
            _buildDetailedStatRow('Tackles', '${stats['tackles'] ?? 0}'),
            _buildDetailedStatRow('Blocks', '${stats['blocks'] ?? 0}'),
            _buildDetailedStatRow(
              'Interceptions',
              '${stats['interceptions'] ?? 0}',
            ),
            _buildDetailedStatRow('Clearances', '${stats['clearances'] ?? 0}'),
            _buildDetailedStatRow(
              'Penalty Saves',
              '${stats['penaltySaves'] ?? 0}',
            ),
            _buildDetailedStatRow(
              'Goals Against',
              '${stats['goalsAgainst'] ?? 0}',
            ),
            _buildDetailedStatRow(
              'Yellow Cards',
              '${stats['yellowCards'] ?? 0}',
            ),
            _buildDetailedStatRow('Red Cards', '${stats['redCards'] ?? 0}'),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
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
}

class _PlayerPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 1;

    // Draw grid pattern
    for (int i = 0; i < size.width; i += 20) {
      canvas.drawLine(
        Offset(i.toDouble(), 0),
        Offset(i.toDouble(), size.height),
        paint,
      );
    }
    for (int i = 0; i < size.height; i += 20) {
      canvas.drawLine(
        Offset(0, i.toDouble()),
        Offset(size.width, i.toDouble()),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
