import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/scoring_controller.dart';
import '../../models/scoring_model.dart';
import '../../widgets/player_card.dart';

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
  final List<String> teams = ['All', 'Arsenal', 'Chelsea', 'Liverpool', 'Manchester City', 'Manchester United'];

  @override
  void initState() {
    super.initState();
    _loadSampleData();
  }

  void _loadSampleData() {
    // Load sample player data for demonstration
    // In a real app, this would come from your player service
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Players & Scoring'),
        actions: [
          IconButton(
            icon: Icon(_showBreakdown ? Icons.visibility_off : Icons.visibility),
            onPressed: () {
              setState(() {
                _showBreakdown = !_showBreakdown;
              });
            },
            tooltip: 'Toggle breakdown',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and filters
          _buildSearchAndFilters(),
          
          // Content
          Expanded(
            child: Obx(() {
              if (_scoringController.isLoading.value) {
                return _buildLoadingView();
              }
              
              if (_scoringController.errorMessage.value.isNotEmpty) {
                return _buildErrorView();
              }
              
              return _buildPlayersList();
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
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
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                child: DropdownButtonFormField<String>(
                  value: _selectedPosition,
                  decoration: InputDecoration(
                    labelText: 'Position',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: positions.map((position) {
                    return DropdownMenuItem(
                      value: position,
                      child: Text(position),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedPosition = value!;
                    });
                  },
                ),
              ),
              
              const SizedBox(width: 12),
              
              // Team filter
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedTeam,
                  decoration: InputDecoration(
                    labelText: 'Team',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: teams.map((team) {
                    return DropdownMenuItem(
                      value: team,
                      child: Text(team),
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
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'Error loading players',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _scoringController.errorMessage.value,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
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
    // Sample player data for demonstration
    final samplePlayers = _getSamplePlayers();
    final filteredPlayers = _filterPlayers(samplePlayers);

    if (filteredPlayers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No players found',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade500,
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
            playerId: player['id'],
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

  List<Map<String, dynamic>> _getSamplePlayers() {
    return [
      {
        'id': '1',
        'name': 'Erling Haaland',
        'position': 'FWD',
        'team': 'Manchester City',
        'photoUrl': null,
        'matchStats': PlayerMatchStats(
          goals: 2,
          assists: 1,
          minutes: 90,
          shotsOnTarget: 3,
          keyPasses: 2,
        ),
        'scoringResult': _scoringController.scorePlayerLocally(
          stats: PlayerMatchStats(
            goals: 2,
            assists: 1,
            minutes: 90,
            shotsOnTarget: 3,
            keyPasses: 2,
          ),
          position: 'FWD',
        ),
      },
      {
        'id': '2',
        'name': 'Kevin De Bruyne',
        'position': 'MID',
        'team': 'Manchester City',
        'photoUrl': null,
        'matchStats': PlayerMatchStats(
          goals: 1,
          assists: 2,
          minutes: 85,
          shotsOnTarget: 2,
          keyPasses: 5,
        ),
        'scoringResult': _scoringController.scorePlayerLocally(
          stats: PlayerMatchStats(
            goals: 1,
            assists: 2,
            minutes: 85,
            shotsOnTarget: 2,
            keyPasses: 5,
          ),
          position: 'MID',
        ),
      },
      {
        'id': '3',
        'name': 'Virgil van Dijk',
        'position': 'DEF',
        'team': 'Liverpool',
        'photoUrl': null,
        'matchStats': PlayerMatchStats(
          goals: 0,
          assists: 0,
          minutes: 90,
          cleanSheet: true,
          tackles: 3,
          interceptions: 2,
        ),
        'scoringResult': _scoringController.scorePlayerLocally(
          stats: PlayerMatchStats(
            goals: 0,
            assists: 0,
            minutes: 90,
            cleanSheet: true,
            tackles: 3,
            interceptions: 2,
          ),
          position: 'DEF',
        ),
      },
      {
        'id': '4',
        'name': 'Alisson Becker',
        'position': 'GK',
        'team': 'Liverpool',
        'photoUrl': null,
        'matchStats': PlayerMatchStats(
          goals: 0,
          assists: 0,
          minutes: 90,
          cleanSheet: true,
          saves: 4,
          penaltySaves: 1,
        ),
        'scoringResult': _scoringController.scorePlayerLocally(
          stats: PlayerMatchStats(
            goals: 0,
            assists: 0,
            minutes: 90,
            cleanSheet: true,
            saves: 4,
            penaltySaves: 1,
          ),
          position: 'GK',
        ),
      },
    ];
  }

  List<Map<String, dynamic>> _filterPlayers(List<Map<String, dynamic>> players) {
    return players.where((player) {
      // Search filter
      if (_searchController.text.isNotEmpty) {
        final searchTerm = _searchController.text.toLowerCase();
        final playerName = player['name'].toString().toLowerCase();
        final teamName = player['team'].toString().toLowerCase();
        
        if (!playerName.contains(searchTerm) && !teamName.contains(searchTerm)) {
          return false;
        }
      }
      
      // Position filter
      if (_selectedPosition != 'All' && player['position'] != _selectedPosition) {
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
        title: Text(player['name']),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Position: ${player['position']}'),
            Text('Team: ${player['team']}'),
            if (player['scoringResult'] != null) ...[
              const SizedBox(height: 16),
              Text(
                'Total Points: ${player['scoringResult'].pointsTotal}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text('Breakdown: ${player['scoringResult'].breakdownString}'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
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
