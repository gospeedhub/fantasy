import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_player_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/skeletons/player_details_skeleton.dart';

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
  final ScrollController _scrollController = ScrollController();
  double _appBarOpacity = 0.0;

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

    _scrollController.addListener(() {
      final double offset = _scrollController.offset;
      final double expandedHeight = Responsive.isMobile(context)
          ? 250.0
          : (Responsive.isTablet(context) ? 280.0 : 300.0);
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
        ToastService.showError('No player data provided.');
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
        ToastService.showError('No player data provided.');
        Get.back();
      }
    } catch (e) {
      print('Error in _initializePlayer: $e');
      print('Stack trace: ${StackTrace.current}');
      ToastService.showError('Failed to load player data. Please try again.');
      Get.back();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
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
        // final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
        // ToastService.showSuccess(
        //   'Loaded ${detailedPlayer.name} from $dataSource.',
        // );
      }
    } catch (e) {
      print('Error loading player details: $e');
      setState(() {
        _isLoading = false;
      });
      ToastService.showError(
        'Failed to load player details. Please try again.',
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
        print('PlayerDetailsScreen: _player is null, showing skeleton');
        return const PlayerDetailsSkeleton();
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
                          _buildPlayerInfo(),
                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 24.0
                                : Responsive.isTablet(context)
                                ? 32.0
                                : 40.0,
                          ),
                          _buildPlayerStats(),
                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 24.0
                                : Responsive.isTablet(context)
                                ? 32.0
                                : 40.0,
                          ),
                          _buildDetailedStats(),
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
    } catch (e, stackTrace) {
      print('Error in PlayerDetailsScreen build method: $e');
      print('Stack trace: $stackTrace');

      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Player Details',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 23,
                tablet: 25,
                desktop: 27,
              ),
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
                size: Responsive.isMobile(context)
                    ? 64.0
                    : Responsive.isTablet(context)
                    ? 72.0
                    : 80.0,
                color: Theme.of(context).colorScheme.error,
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              Text(
                'Error loading player details',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              Text(
                'Please try again later',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey[600],
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 24.0
                    : Responsive.isTablet(context)
                    ? 28.0
                    : 32.0,
              ),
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
      final bool isDark = Theme.of(context).brightness == Brightness.dark;

      return SliverAppBar(
        expandedHeight: Responsive.isMobile(context)
            ? 250.0
            : Responsive.isTablet(context)
            ? 280.0
            : 300.0,
        pinned: true,
        backgroundColor: isDark
            ? const Color(0xFF1A1A1A)
            : const Color(0xFFF8F9FA),
        elevation: _appBarOpacity > 0.5 ? 3 : 0,
        shadowColor: Colors.black.withOpacity(0.4),
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        centerTitle: true,
        title: Opacity(
          opacity: _appBarOpacity,
          child: IgnorePointer(
            ignoring: _appBarOpacity < 0.5,
            child: MainAppBar(title: _player?.name, showProfile: true),
          ),
        ),
        flexibleSpace: FlexibleSpaceBar(
          centerTitle: true,
          title: Opacity(
            opacity: (1.0 - _appBarOpacity * 1.5).clamp(0.0, 1.0),
            child: Text(
              _player?.name ?? 'Player Details',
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
                    width: Responsive.isMobile(context)
                        ? 120.0
                        : Responsive.isTablet(context)
                        ? 140.0
                        : 160.0,
                    height: Responsive.isMobile(context)
                        ? 120.0
                        : Responsive.isTablet(context)
                        ? 140.0
                        : 160.0,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(
                        Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                      ),
                      child: _player?.fullPhotoUrl.isNotEmpty == true
                          ? Image.network(
                              _player!.fullPhotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.person,
                                  size: Responsive.isMobile(context)
                                      ? 60.0
                                      : Responsive.isTablet(context)
                                      ? 70.0
                                      : 80.0,
                                  color: AppTheme.primaryColor,
                                );
                              },
                            )
                          : Icon(
                              Icons.person,
                              size: Responsive.isMobile(context)
                                  ? 60.0
                                  : Responsive.isTablet(context)
                                  ? 70.0
                                  : 80.0,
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
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Player Information',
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
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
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
                ? 100.0
                : Responsive.isTablet(context)
                ? 120.0
                : 140.0,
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
            child: Text(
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
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Appearances',
                    '${stats['appearances'] ?? 0}',
                    Icons.sports_soccer,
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
                  child: _buildStatCard(
                    'Goals',
                    '${stats['goals'] ?? 0}',
                    Icons.sports_soccer,
                    color: Colors.blue,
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
                  child: _buildStatCard(
                    'Assists',
                    '${stats['assists'] ?? 0}',
                    Icons.assistant,
                    color: Colors.green,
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
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Minutes',
                    '${stats['minutesPlayed'] ?? 0}',
                    Icons.timer,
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
                  child: _buildStatCard(
                    'Clean Sheets',
                    '${stats['cleanSheets'] ?? 0}',
                    Icons.shield,
                    color: Colors.orange,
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
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detailed Statistics',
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
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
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
      padding: EdgeInsets.symmetric(
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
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
          Expanded(
            flex: 1,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 16,
                  tablet: 18,
                  desktop: 20,
                ),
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
      height: Responsive.isMobile(context)
          ? 130.0
          : Responsive.isTablet(context)
          ? 150.0
          : 170.0,
      padding: Responsive.responsivePadding(context),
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
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color ?? AppTheme.primaryColor,
            size: Responsive.isMobile(context)
                ? 24.0
                : Responsive.isTablet(context)
                ? 28.0
                : 32.0,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
          ),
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
              color: color ?? AppTheme.primaryColor,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 8.0,
          ),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 12,
                  tablet: 13,
                  desktop: 14,
                ),
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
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
