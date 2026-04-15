import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/scoring_controller.dart';
import '../../models/scoring_model.dart';
import '../../widgets/player_card.dart';
import '../../utils/responsive.dart';
import '../../services/api_service.dart';
import '../../routes/app_router.dart';

class PlayersListScreen extends StatefulWidget {
  const PlayersListScreen({Key? key}) : super(key: key);

  @override
  State<PlayersListScreen> createState() => _PlayersListScreenState();
}

class _PlayersListScreenState extends State<PlayersListScreen> {
  final ScoringController _scoringController = Get.find<ScoringController>();
  final TextEditingController _searchController = TextEditingController();
  String _selectedPosition = 'All';
  String _selectedTeam = 'All';
  bool _showBreakdown = false;

  final List<String> positions = ['All', 'GK', 'DEF', 'MID', 'FWD'];
  List<String> teams = ['All'];

  // Add Gameweek selector
  int _selectedGameweek = 0; // 0 means Total (season) view
  List<int> _availableGameweeks = [];

  List<Map<String, dynamic>> _players = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadGameweekInfo();
    _loadPlayers();
  }

  Future<void> _loadGameweekInfo() async {
    try {
      final apiService = ApiService();
      final gwData = await apiService.getCurrentGameweek();
      final current = gwData['current'] as int? ?? 1;

      if (mounted) {
        setState(() {
          // Generate list from 1 to current gameweek
          _availableGameweeks = List.generate(current, (i) => i + 1);
        });
      }
    } catch (e) {
      print('[ERROR] Failed to load gameweek info in PlayersListScreen: $e');
      if (mounted) {
        setState(() {
          _availableGameweeks = [1];
        });
      }
    }
  }

  /// Loads player data with scoring information from the scoring controller.
  ///
  /// This method fetches all players with their current fantasy points and statistics,
  /// updates the UI state with the loaded data, and handles any errors that occur
  /// during the loading process. It also updates the last refresh timestamp for
  /// user reference.
  ///
  /// The method includes comprehensive error handling with user-friendly error messages
  /// and retry functionality through snackbar actions.
  Future<void> _loadPlayers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final players = await _scoringController.getAllPlayersWithPoints(
        gameweek: _selectedGameweek > 0 ? _selectedGameweek : null,
      );
      setState(() {
        _players = players;
        _isLoading = false;
      });

      // Extract unique team names from players data
      _updateTeamsList(players);
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error loading players: $e');
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load players: $e'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _loadPlayers,
            ),
          ),
        );
      }
    }
  }

  /// Refresh players data with loading indicator
  Future<void> _refreshPlayers() async {
    try {
      await _loadPlayers();
    } catch (e) {
      print('Error refreshing players: $e');
    }
  }

  /// Clear filters and reload data
  Future<void> _clearFiltersAndReload() async {
    setState(() {
      _selectedPosition = 'All';
      _selectedTeam = 'All';
      _selectedGameweek = 0;
      _searchController.clear();
    });
    await _refreshPlayers();
  }

  /// Update teams list from players data
  void _updateTeamsList(List<Map<String, dynamic>> players) {
    final uniqueTeams = <String>{};

    for (final player in players) {
      final teamName = player['teamName'] as String?;
      if (teamName != null && teamName.isNotEmpty) {
        uniqueTeams.add(teamName);
      }
    }

    final sortedTeams = ['All', ...uniqueTeams.toList()..sort()];

    setState(() {
      teams = sortedTeams;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MainAppBar(
        title: 'Players Points',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
        actions: [
          // Toggle breakdown button
          IconButton(
            icon: Icon(
              _showBreakdown ? Icons.visibility_off : Icons.visibility,
            ),
            onPressed: () {
              setState(() {
                _showBreakdown = !_showBreakdown;
              });
            },
            tooltip: 'Toggle breakdown',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshPlayers,
        child: Column(
          children: [
            // Search and filters
            _buildSearchAndFilters(),

            // Content
            Expanded(
              child: _isLoading ? _buildLoadingView() : _buildPlayersList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withOpacity(0.3)
                    : Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 3,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              // Search bar
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search players...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onChanged: (value) {
                  setState(() {});
                },
              ),

              const SizedBox(height: 12),

              // Filters
              Row(
                children: [
                  // Position filter
                  Expanded(
                    flex: 1,
                    child: DropdownButtonFormField<String>(
                      value: _selectedPosition,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Position',
                        labelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                          vertical: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                        ),
                      ),
                      style: GoogleFonts.poppins(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      items: positions.map((position) {
                        return DropdownMenuItem(
                          value: position,
                          child: Text(
                            position,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: GoogleFonts.poppins(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 14,
                                tablet: 15,
                                desktop: 16,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedPosition = value!;
                        });
                      },
                    ),
                  ),

                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 6.0
                        : Responsive.isTablet(context)
                        ? 8.0
                        : 12.0,
                  ),

                  // Team filter
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: _selectedTeam,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Team',
                        labelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                          vertical: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                        ),
                      ),
                      style: GoogleFonts.poppins(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      items: teams.map((team) {
                        return DropdownMenuItem(
                          value: team,
                          child: Text(
                            team,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: GoogleFonts.poppins(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 14,
                                tablet: 15,
                                desktop: 16,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedTeam = value!;
                        });
                      },
                    ),
                  ),

                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 6.0
                        : Responsive.isTablet(context)
                        ? 8.0
                        : 12.0,
                  ),

                  // Gameweek filter
                  Expanded(
                    flex: 1,
                    child: DropdownButtonFormField<int>(
                      value: _selectedGameweek,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Week',
                        labelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                          vertical: Responsive.isMobile(context)
                              ? 8.0
                              : Responsive.isTablet(context)
                              ? 12.0
                              : 16.0,
                        ),
                      ),
                      style: GoogleFonts.poppins(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      items: [
                        DropdownMenuItem<int>(
                          value: 0,
                          child: Text(
                            'Total',
                            style: GoogleFonts.poppins(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 14,
                                tablet: 15,
                                desktop: 16,
                              ),
                            ),
                          ),
                        ),
                        ..._availableGameweeks.map((gw) {
                          return DropdownMenuItem<int>(
                            value: gw,
                            child: Text(
                              'GW $gw',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: GoogleFonts.poppins(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 14,
                                  tablet: 15,
                                  desktop: 16,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedGameweek = value!;
                        });
                        // Instantly load new API data for the gameweek
                        _loadPlayers();
                      },
                    ),
                  ),
                ],
              ),

              // Clear filters button
              if (_selectedPosition != 'All' ||
                  _selectedTeam != 'All' ||
                  _selectedGameweek != 0 ||
                  _searchController.text.isNotEmpty) ...[
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _clearFiltersAndReload,
                    icon: Icon(
                      Icons.clear_all,
                      size: Responsive.isMobile(context)
                          ? 18.0
                          : Responsive.isTablet(context)
                          ? 20.0
                          : 22.0,
                    ),
                    label: Text(
                      'Clear Filters & Reload',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        vertical: Responsive.isMobile(context)
                            ? 12.0
                            : Responsive.isTablet(context)
                            ? 16.0
                            : 20.0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: ListView.builder(
          padding: Responsive.responsivePadding(context),
          itemCount: 10,
          itemBuilder: (context, index) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              child: const PlayerCardSkeleton(),
            );
          },
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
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
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'Error loading players',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                fontWeight: FontWeight.w600,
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
              _scoringController.errorMessage.value,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ElevatedButton(
              onPressed: () {
                _scoringController.clearError();
                _scoringController.loadScoringConfig();
              },
              style: ElevatedButton.styleFrom(
                padding: Responsive.responsivePadding(context),
              ),
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(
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

  Widget _buildPlayersList() {
    // Use real mock data from PremierLeagueService
    final playersWithScoring = _getPlayersWithScoring();
    final filteredPlayers = _filterPlayers(playersWithScoring);

    if (filteredPlayers.isEmpty) {
      return Center(
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: Responsive.isMobile(context)
                    ? 64.0
                    : Responsive.isTablet(context)
                    ? 72.0
                    : 80.0,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              Text(
                'No players found',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.w600,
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
                'Try adjusting your search or filters',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: ListView.builder(
          padding: Responsive.responsivePadding(context),
          itemCount: filteredPlayers.length,
          itemBuilder: (context, index) {
            final player = filteredPlayers[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              child: PlayerCard(
                playerId: player['id'].toString(),
                playerName: player['name'],
                position: player['position'],
                teamName: player['team'],
                photoUrl: player['photoUrl'],
                matchStats: player['matchStats'],
                scoringResult: player['scoringResult'],
                showBreakdown: _showBreakdown,
                onTap: () => _onPlayerTap(player),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getPlayersWithScoring() {
    return _players.map((player) {
      // Debug: Print player data
      print(
        '[DEBUG] PlayersListScreen: Player ${player['name']} - photoUrl: ${player['photoUrl']}',
      );

      // The players already come with fantasy points from the API
      final fantasy = player['fantasy'] as Map<String, dynamic>?;
      final stats = player['stats'] as Map<String, dynamic>?;

      // Create PlayerMatchStats from the stats data
      final playerStats = PlayerMatchStats(
        goals: stats?['goals'] ?? 0,
        assists: stats?['assists'] ?? 0,
        minutes: stats?['minutesPlayed'] ?? stats?['minutes'] ?? 0,
        shotsOnTarget: stats?['shotsOnTarget'] ?? 0,
        keyPasses: stats?['keyPasses'] ?? 0,
        cleanSheet: stats?['cleanSheet'] ?? false,
        tackles: stats?['tackles'] ?? 0,
        blocks: stats?['blocks'] ?? 0,
        interceptions: stats?['interceptions'] ?? 0,
        clearances: stats?['clearances'] ?? 0,
        saves: stats?['saves'] ?? 0,
        penaltySaves: stats?['penaltySaves'] ?? 0,
        goalsAgainst: stats?['goalsAgainst'] ?? 0,
        yellowCards: stats?['yellowCards'] ?? 0,
        redCards: stats?['redCards'] ?? 0,
      );

      // Create ScoringResult from fantasy data
      final scoringResult = ScoringResult(
        pointsTotal: fantasy?['pointsTotal'] ?? 0,
        breakdown: Map<String, int>.from(fantasy?['breakdown'] ?? {}),
      );

      final posRaw = player['position']?.toString() ?? '';
      final posCode = _canonicalPositionCode(posRaw) ?? posRaw;

      return {
        'id': player['id'].toString(),
        'name': player['name'],
        'position': posCode,
        'team': player['teamName'],
        'teamShortName': player['teamShortName'] ?? '',
        'nationality': player['nationality'] ?? '',
        'age': player['age'],
        'photoUrl': player['photoUrl'],
        'matchStats': playerStats,
        'scoringResult': scoringResult,
      };
    }).toList();
  }

  /// Normalizes API/display position strings to GK / DEF / MID / FWD.
  String? _canonicalPositionCode(Object? raw) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    final upper = s.toUpperCase();
    if (['GK', 'DEF', 'MID', 'FWD'].contains(upper)) return upper;
    switch (s.toLowerCase()) {
      case 'goalkeeper':
        return 'GK';
      case 'defender':
        return 'DEF';
      case 'midfielder':
        return 'MID';
      case 'forward':
      case 'striker':
        return 'FWD';
      default:
        return null;
    }
  }

  bool _matchesPlayerSearch(Map<String, dynamic> player, String searchTerm) {
    if (searchTerm.isEmpty) return true;
    final pos = player['position']?.toString() ?? '';
    final display = ScoringSystem.getPositionDisplayName(pos);
    final haystacks = <String>[
      player['name']?.toString() ?? '',
      player['team']?.toString() ?? '',
      player['teamShortName']?.toString() ?? '',
      pos,
      display,
      player['nationality']?.toString() ?? '',
      player['age']?.toString() ?? '',
    ];
    return haystacks.any((t) => t.toLowerCase().contains(searchTerm));
  }

  List<Map<String, dynamic>> _filterPlayers(
    List<Map<String, dynamic>> players,
  ) {
    return players.where((player) {
      if (_searchController.text.isNotEmpty) {
        final searchTerm = _searchController.text.toLowerCase().trim();
        if (!_matchesPlayerSearch(player, searchTerm)) {
          return false;
        }
      }

      if (_selectedPosition != 'All') {
        final code =
            _canonicalPositionCode(player['position']) ??
            player['position']?.toString();
        if (code != _selectedPosition) {
          return false;
        }
      }

      if (_selectedTeam != 'All' && player['team'] != _selectedTeam) {
        return false;
      }

      return true;
    }).toList();
  }

  void _onPlayerTap(Map<String, dynamic> player) {
    // Show player details or scoring breakdown
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          player['name'],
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
        contentPadding: Responsive.responsivePadding(context),
        content: responsiveDialogContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Position: ${player['position']}',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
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
                'Team: ${player['team']}',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              if (player['scoringResult'] != null) ...[
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 16.0
                      : Responsive.isTablet(context)
                      ? 20.0
                      : 24.0,
                ),
                Text(
                  'Total Points: ${player['scoringResult'].pointsTotal}',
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
                  'Breakdown: ${player['scoringResult'].breakdownString}',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget responsiveDialogContent(BuildContext context, Widget child) {
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.isDesktop(context)
              ? Responsive.maxContentWidth(context) * 0.5
              : double.infinity,
        ),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
