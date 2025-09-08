import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../controllers/team_controller.dart';
import '../../services/premier_league_service.dart';
import '../../services/scoring_service.dart';
import '../../models/premier_league_player_model.dart';
import 'team_preview_screen.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({super.key});

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen>
    with TickerProviderStateMixin {
  final TeamController _teamController = Get.find<TeamController>();
  final PremierLeagueService _service = Get.find<PremierLeagueService>();
  final ScoringService _scoringService = ScoringService();
  
  late TabController _tabController;
  bool _isLoading = true;
  List<PremierLeaguePlayer> _selectedPlayers = [];
  List<PremierLeaguePlayer> _substitutes = [];
  Map<String, dynamic> _teamStats = {};
  double _totalScore = 0.0;
  String _teamName = 'My Team';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadTeamData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTeamData() async {
    try {
      setState(() {
        _isLoading = true;
      });

      // First, try to load the saved team from Firebase
      final teamLoaded = await _teamController.loadGeneralFantasyTeam();
      
      if (teamLoaded) {
        // Team loaded successfully from Firebase
        final teamData = _teamController.currentSavedTeam.value;
        if (teamData != null) {
          _teamName = teamData.teamName;
          await _loadPlayersWithStats(teamData.selectedPlayers, teamData.substitutes);
          print('✅ Team loaded from Firebase: ${_selectedPlayers.length} selected, ${_substitutes.length} substitutes');
        } else {
          // Use current controller state as fallback
          _selectedPlayers = List.from(_teamController.selected);
          _substitutes = [];
          _teamName = _teamController.teamName.value;
          print('⚠️ Team data loaded but no saved team found');
        }
      } else {
        // No saved team found, use current controller state
        _selectedPlayers = List.from(_teamController.selected);
        _substitutes = [];
        _teamName = _teamController.teamName.value;
        print('⚠️ No saved team found, using current state: ${_selectedPlayers.length} players');
      }
      
      // Calculate team stats
      await _calculateTeamStats();
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('❌ Error loading team data: $e');
      Get.snackbar(
        'Error',
        'Failed to load team data: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }


  Future<void> _loadPlayersWithStats(List<String> selectedPlayerIds, List<String> substituteIds) async {
    try {
      // Load selected players with stats
      final selectedFutures = selectedPlayerIds.map(_fetchPlayerWithStats);
      final selectedPlayers = (await Future.wait(selectedFutures))
          .whereType<PremierLeaguePlayer>()
          .toList();

      // Load substitutes with stats
      final substituteFutures = substituteIds.map(_fetchPlayerWithStats);
      final substitutes = (await Future.wait(substituteFutures))
          .whereType<PremierLeaguePlayer>()
          .toList();

      setState(() {
        _selectedPlayers = selectedPlayers;
        _substitutes = substitutes;
      });
    } catch (e) {
      print('❌ Error loading players with stats: $e');
      // Fallback to basic player data
      final selectedPlayers = <PremierLeaguePlayer>[];
      final substitutes = <PremierLeaguePlayer>[];
      
      for (final playerId in selectedPlayerIds) {
        try {
          final player = await _service.getPlayerDetails(playerId);
          selectedPlayers.add(player);
        } catch (e) {
          print('❌ Error loading player $playerId: $e');
        }
      }
      
      for (final playerId in substituteIds) {
        try {
          final player = await _service.getPlayerDetails(playerId);
          substitutes.add(player);
        } catch (e) {
          print('❌ Error loading substitute $playerId: $e');
        }
      }
      
      setState(() {
        _selectedPlayers = selectedPlayers;
        _substitutes = substitutes;
      });
    }
  }

  Future<PremierLeaguePlayer?> _fetchPlayerWithStats(String playerId) async {
    try {
      // Get basic player details first
      final player = await _service.getPlayerDetails(playerId);

      // Then get scoring stats
      final stats = await _scoringService.getPlayerStatistics(playerId);
      final fantasy = stats['fantasy'] as Map<String, dynamic>?;
      final total = (fantasy?['pointsTotal'] as num?)?.toInt() ?? 0;

      // Return player with updated total points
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
    } catch (e) {
      debugPrint('Error loading player $playerId: $e');
      // Try at least the base details as a fallback
      try {
        return await _service.getPlayerDetails(playerId);
      } catch (fallback) {
        debugPrint('Fallback failed for $playerId: $fallback');
        return null;
      }
    }
  }

  Future<void> _calculateTeamStats() async {
    final allPlayers = [..._selectedPlayers, ..._substitutes];
    
    final totalFantasyPoints = allPlayers.fold<int>(
      0,
      (sum, p) => sum + p.totalPoints,
    );

    final averagePoints = allPlayers.isNotEmpty ? totalFantasyPoints / allPlayers.length : 0.0;

    final sorted = List<PremierLeaguePlayer>.from(allPlayers)
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    final topPerformers = sorted.take(3).toList();

    // Calculate position distribution
    Map<String, int> positionCount = {};
    Map<String, double> positionScores = {};
    
    for (var player in allPlayers) {
      positionCount[player.position] = (positionCount[player.position] ?? 0) + 1;
      positionScores[player.position] = (positionScores[player.position] ?? 0.0) + player.totalPoints.toDouble();
    }

    setState(() {
      _totalScore = totalFantasyPoints.toDouble();
      _teamStats = {
        'totalFantasyPoints': totalFantasyPoints,
        'averagePoints': averagePoints,
        'topPerformers': topPerformers,
        'totalPlayers': allPlayers.length,
        'selectedPlayersCount': _selectedPlayers.length,
        'substitutesCount': _substitutes.length,
        'positionCount': positionCount,
        'positionScores': positionScores,
        'totalScore': totalFantasyPoints.toDouble(),
        'playerCount': allPlayers.length,
        'averageScore': averagePoints,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: const Text(
          'Manage Your Team',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Overview', icon: Icon(Icons.dashboard)),
            Tab(text: 'Players', icon: Icon(Icons.people)),
            Tab(text: 'Stats', icon: Icon(Icons.analytics)),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : (_selectedPlayers.isEmpty && _substitutes.isEmpty)
              ? _buildNoTeamState()
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOverviewTab(),
                    _buildPlayersTab(),
                    _buildStatsTab(),
                  ],
                ),
      bottomNavigationBar: const MainBottomNav(currentIndex: 1),
    );
  }


  void _showDeleteConfirmationDialog() {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.red, size: 24),
            const SizedBox(width: 8),
            const Text('Delete Team'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete your fantasy team?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This action will:',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Permanently delete your team from Firebase',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.red[700],
                    ),
                  ),
                  Text(
                    '• Remove all player selections and statistics',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.red[700],
                    ),
                  ),
                  Text(
                    '• Clear your team formation and settings',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.red[700],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This action cannot be undone.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _deleteTeam,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Team'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTeam() async {
    try {
      // Close the dialog first
      Get.back();
      
      // Show loading indicator
      Get.dialog(
        const Center(
          child: CircularProgressIndicator(),
        ),
        barrierDismissible: false,
      );

      // Delete the team
      final success = await _teamController.deleteGeneralFantasyTeam();
      
      // Close loading dialog
      Get.back();
      
      if (success) {
        // Clear local UI state
        setState(() {
          _selectedPlayers.clear();
          _substitutes.clear();
          _teamStats.clear();
          _totalScore = 0.0;
          _teamName = 'My Team';
        });
        
        // Show success message
        Get.snackbar(
          'Success',
          'Your fantasy team has been deleted successfully',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(milliseconds: 1500),
        );
        
        // Wait a moment for the snackbar to show, then navigate back
        await Future.delayed(const Duration(milliseconds: 300));
        Get.back(); // Go back to previous screen (likely home)
      } else {
        // Show error message if deletion failed
        Get.snackbar(
          'Error',
          'Failed to delete team. Please try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      // Close loading dialog if still open
      if (Get.isDialogOpen == true) {
        Get.back();
      }
      
      Get.snackbar(
        'Error',
        'Failed to delete team: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Widget _buildNoTeamState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sports_soccer,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No Team Created',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your fantasy team to start managing it',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Get.toNamed('/league/team-selection'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: const Text('Create Team'),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team Score Card
          _buildTeamScoreCard(),
          const SizedBox(height: 16),
          // Formation Card
          _buildFormationCard(),
          const SizedBox(height: 16),
          // Quick Actions
          _buildQuickActionsCard(),
        ],
      ),
    );
  }

  Widget _buildTeamScoreCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.accentColor, AppTheme.accentColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentColor.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team Name
          Row(
            children: [
              Icon(
                Icons.sports_soccer,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _teamName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Total Team Score',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _totalScore.toStringAsFixed(1),
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatItem('Starting XI', _selectedPlayers.length.toString()),
              const SizedBox(width: 24),
              _buildStatItem('Substitutes', _substitutes.length.toString()),
              const SizedBox(width: 24),
              _buildStatItem('Avg Score', (_teamStats['averageScore'] ?? 0.0).toStringAsFixed(1)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildFormationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Formation',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Obx(() {
            final formation = _teamController.selectedFormation.value;
            if (formation == null) {
              return const Text('No formation selected');
            }
            
            return Column(
              children: [
                Text(
                  formation.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  formation.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Actions',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'Edit Team',
                  Icons.edit,
                  () => Get.snackbar(
                    'info',
                     'you cant edit team now, wait for the next team draft window',
                      backgroundColor: Colors.blueAccent,
                      colorText: Colors.white,),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  'View Team',
                  Icons.visibility,
                  () => Get.to(() => const TeamPreviewScreen(isViewMode: true)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDeleteButton(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteButton() {
    return GestureDetector(
      onTap: _showDeleteConfirmationDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Text(
              'Delete Team',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: AppTheme.accentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.accentColor, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.accentColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayersTab() {
    final allPlayers = [..._selectedPlayers, ..._substitutes];
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: allPlayers.length + 2, // +2 for section headers
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildSectionHeader('Starting XI', _selectedPlayers.length);
        } else if (index == _selectedPlayers.length + 1) {
          return _buildSectionHeader('Substitutes', _substitutes.length);
        } else if (index <= _selectedPlayers.length) {
          final player = _selectedPlayers[index - 1];
          return _buildPlayerCard(player, isSubstitute: false);
        } else {
          final player = _substitutes[index - _selectedPlayers.length - 2];
          return _buildPlayerCard(player, isSubstitute: true);
        }
      },
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12, top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.accentColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.accentColor,
            ),
          ),
          const Spacer(),
          Text(
            '$count players',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard(PremierLeaguePlayer player, {required bool isSubstitute}) {
    final colors = {
      'GK': Colors.blue,
      'DEF': Colors.green,
      'MID': Colors.orange,
      'FWD': Colors.red,
    };
    final positionColor = colors[player.position] ?? Colors.grey;
    final playerScore = player.totalPoints;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSubstitute 
              ? Colors.grey.withOpacity(0.3)
              : positionColor.withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
         
          const SizedBox(width: 12),
          // Player Image
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey[200],
            ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  player.fullPhotoUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.person,
                    color: Colors.grey[400],
                  ),
                ),
              ),
          ),
          const SizedBox(width: 12),
          // Player Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        player.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (isSubstitute)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'SUB',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${player.position} • ${player.teamShortName}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          // Player Score
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: playerScore > 0 
                  ? AppTheme.accentColor.withOpacity(0.1)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${playerScore} pts',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: playerScore > 0 ? AppTheme.accentColor : Colors.grey[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team Overview Stats
          _buildTeamOverviewStats(),
          const SizedBox(height: 16),
          // Top Performers
          _buildTopPerformersCard(),
          const SizedBox(height: 16),
          // Position Distribution
          _buildPositionDistributionCard(),
          const SizedBox(height: 16),
          // Team Performance
          _buildTeamPerformanceCard(),
        ],
      ),
    );
  }

  Widget _buildTeamOverviewStats() {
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
                  Icons.sports_soccer,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Team Statistics',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildOverviewCard(
                    'Total Points',
                    '${_teamStats['totalFantasyPoints'] ?? 0}',
                    Icons.emoji_events_outlined,
                    AppTheme.accentColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildOverviewCard(
                    'Average Points',
                    '${(_teamStats['averagePoints'] ?? 0.0).toStringAsFixed(1)}',
                    Icons.trending_up,
                    AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildOverviewCard(
                    'Total Players',
                    '${_teamStats['totalPlayers'] ?? 0}',
                    Icons.groups_2,
                    Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewCard(
      String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTopPerformersCard() {
    final topPerformers =
        _teamStats['topPerformers'] as List<PremierLeaguePlayer>? ?? [];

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
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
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
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 16,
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

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$position',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  '${player.teamShortName} • ${player.position}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${player.totalPoints} pts',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPositionDistributionCard() {
    final positionCount = _teamStats['positionCount'] as Map<String, int>? ?? {};
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Position Distribution',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ...positionCount.entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      entry.key,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: LinearProgressIndicator(
                      value: entry.value / 11.0,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(AppTheme.accentColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    entry.value.toString(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildTeamPerformanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Team Performance',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildPerformanceMetric(
                  'Total Score',
                  _totalScore.toStringAsFixed(1),
                  Icons.star,
                ),
              ),
              Expanded(
                child: _buildPerformanceMetric(
                  'Average Score',
                  (_teamStats['averageScore'] ?? 0.0).toStringAsFixed(1),
                  Icons.trending_up,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceMetric(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: AppTheme.accentColor, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: AppTheme.accentColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey[600],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// TODO: Will be used when draft window is open implementation to navigate to team builder screen
// TODO: Uncomment and implement when team editing functionality is enabled
/*
  String? _teamId;

  String? _getTeamIdFromPlayers() {
    // Get team ID from the first selected player (all players should be from the same team)
    if (_selectedPlayers.isNotEmpty) {
      return _selectedPlayers.first.teamId;
    }
    return null;
  }

  void _navigateToEditTeam() {
    if (_teamId != null && _teamName.isNotEmpty) {
      // Navigate to team builder with the selected team context
      Get.toNamed('/team-builder', arguments: {
        'teamId': _teamId,
        'teamName': _teamName,
        'bottomNavIndex': 0, // Keep home index when coming from team management
      });
    } else {
      // Fallback to regular team builder
      Get.toNamed('/team-builder');
    }
  }

  // In _loadPlayersWithStats method, add:
  // _teamId = _getTeamIdFromPlayers();

  // In _deleteTeam method, add:
  // _teamId = null;

  // In _buildQuickActionsCard, replace the Edit Team button with:
  // Expanded(
  //   child: _buildActionButton(
  //     'Edit Team',
  //     Icons.edit,
  //     () => _navigateToEditTeam(),
  //   ),
  // ),
*/
