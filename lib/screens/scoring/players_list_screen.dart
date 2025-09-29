import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/scoring_controller.dart';
import '../../models/scoring_model.dart';
import '../../theme/theme.dart';
import '../../widgets/player_card.dart';
import '../../theme/theme.dart';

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

  List<Map<String, dynamic>> _players = [];
  bool _isLoading = false;
  DateTime? _lastRefreshTime;

  @override
  void initState() {
    super.initState();
    _loadPlayers();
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
      final players = await _scoringController.getAllPlayersWithPoints();
      setState(() {
        _players = players;
        _isLoading = false;
        _lastRefreshTime = DateTime.now();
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Players refreshed successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error refreshing players: $e');
    }
  }

  /// Clear filters and reload data
  Future<void> _clearFiltersAndReload() async {
    setState(() {
      _selectedPosition = 'All';
      _selectedTeam = 'All';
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

  /// Format last refresh time for display
  String _formatLastRefreshTime() {
    if (_lastRefreshTime == null) return 'Never';

    final now = DateTime.now();
    final difference = now.difference(_lastRefreshTime!);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Players & Scoring',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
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
    return Container(
      padding: const EdgeInsets.all(16),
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
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                  ),
                  items: positions.map((position) {
                    return DropdownMenuItem(
                      value: position,
                      child: Text(
                        position,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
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

              const SizedBox(width: 6),

              // Team filter
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: _selectedTeam,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Team',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                  ),
                  items: teams.map((team) {
                    return DropdownMenuItem(
                      value: team,
                      child: Text(
                        team,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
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
            ],
          ),

          // Clear filters button
          if (_selectedPosition != 'All' ||
              _selectedTeam != 'All' ||
              _searchController.text.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _clearFiltersAndReload,
                icon: const Icon(Icons.clear_all, size: 18),
                label: const Text('Clear Filters & Reload'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],

          // Status indicator
          if (_lastRefreshTime != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '${_players.length} players • ',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          TextSpan(
                            text: 'Last updated: ${_formatLastRefreshTime()}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildLoadingView() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 10,
      itemBuilder: (context, index) {
        return const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: PlayerCardSkeleton(),
        );
      },
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'Error loading players',
            style: TextStyle(
              fontSize: 18,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _scoringController.errorMessage.value,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              _scoringController.clearError();
              _scoringController.loadScoringConfig();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayersList() {
    // Use real mock data from PremierLeagueService
    final playersWithScoring = _getPlayersWithScoring();
    final filteredPlayers = _filterPlayers(playersWithScoring);

    if (filteredPlayers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No players found',
              style: TextStyle(
                fontSize: 18,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filteredPlayers.length,
      itemBuilder: (context, index) {
        final player = filteredPlayers[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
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
        minutes: stats?['minutes'] ?? 90,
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

      return {
        'id': player['id'].toString(),
        'name': player['name'],
        'position': player['position'],
        'team': player['teamName'],
        'photoUrl': player['photoUrl'],
        'matchStats': playerStats,
        'scoringResult': scoringResult,
      };
    }).toList();
  }

  List<Map<String, dynamic>> _filterPlayers(
    List<Map<String, dynamic>> players,
  ) {
    return players.where((player) {
      // Search filter
      if (_searchController.text.isNotEmpty) {
        final searchTerm = _searchController.text.toLowerCase();
        final playerName = player['name'].toString().toLowerCase();
        final teamName = player['team'].toString().toLowerCase();

        if (!playerName.contains(searchTerm) &&
            !teamName.contains(searchTerm)) {
          return false;
        }
      }

      // Position filter
      if (_selectedPosition != 'All' &&
          player['position'] != _selectedPosition) {
        return false;
      }

      // Team filter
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
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Position: ${player['position']}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            Text(
              'Team: ${player['team']}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
            if (player['scoringResult'] != null) ...[
              const SizedBox(height: 16),
              Text(
                'Total Points: ${player['scoringResult'].pointsTotal}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Breakdown: ${player['scoringResult'].breakdownString}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
