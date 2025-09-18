import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../controllers/team_controller.dart';
import '../../services/premier_league_service.dart';
import '../../services/scoring_service.dart';
import '../../models/premier_league_player_model.dart';
import 'team_preview_screen.dart';
import 'team_builder_screen.dart';
import '../league/epl_team_selection_screen.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({super.key});

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen>
    with TickerProviderStateMixin {
  late TeamController _teamController;
  late PremierLeagueService _service;
  final ScoringService _scoringService = ScoringService();

  late TabController _tabController;
  bool _isLoading = true;
  bool _isDeleting = false; // Flag to prevent UI glitches during deletion
  List<PremierLeaguePlayer> _selectedPlayers = [];
  List<PremierLeaguePlayer> _substitutes = [];
  Map<String, dynamic> _teamStats = {};
  double _totalScore = 0.0;
  String _teamName = 'My Team';

  @override
  void initState() {
    super.initState();

    // Initialize controllers safely
    try {
      _teamController = Get.find<TeamController>();
      _service = Get.find<PremierLeagueService>();
    } catch (e) {
      print('[ERROR] Error initializing controllers: $e');
      // Handle the case where controllers are not available
      Get.snackbar(
        'Error',
        'Controllers not initialized. Please restart the app.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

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

      // Initialize draft team state
      await _teamController.initializeDraftTeam();

      if (teamLoaded) {
        // Team loaded successfully from Firebase
        final teamData = _teamController.currentSavedTeam.value;
        if (teamData != null) {
          _teamName = teamData.teamName;
          await _loadPlayersWithStats(
            teamData.selectedPlayers,
            teamData.substitutes,
          );
          print(
            '[SUCCESS] Team loaded from Firebase: ${_selectedPlayers.length} selected, ${_substitutes.length} substitutes',
          );
        } else {
          // Use current controller state as fallback
          _selectedPlayers = List.from(_teamController.selected);
          _substitutes = [];
          _teamName = _teamController.teamName.value;
          print('[WARNING] Team data loaded but no saved team found');
        }
      } else {
        // No saved team found, use current controller state
        _selectedPlayers = List.from(_teamController.selected);
        _substitutes = [];
        _teamName = _teamController.teamName.value;
        print(
          '[WARNING] No saved team found, using current state: ${_selectedPlayers.length} players',
        );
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
      print('[ERROR] Error loading team data: $e');
      Get.snackbar(
        'Error',
        'Failed to load team data: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _loadPlayersWithStats(
    List<String> selectedPlayerIds,
    List<String> substituteIds,
  ) async {
    try {
      // Load selected players with stats
      final selectedFutures = selectedPlayerIds.map(_fetchPlayerWithStats);
      final selectedPlayers = (await Future.wait(
        selectedFutures,
      )).whereType<PremierLeaguePlayer>().toList();

      // Load substitutes with stats
      final substituteFutures = substituteIds.map(_fetchPlayerWithStats);
      final substitutes = (await Future.wait(
        substituteFutures,
      )).whereType<PremierLeaguePlayer>().toList();

      setState(() {
        _selectedPlayers = selectedPlayers;
        _substitutes = substitutes;
      });
    } catch (e) {
      print('[ERROR] Error loading players with stats: $e');
      // Fallback to basic player data
      final selectedPlayers = <PremierLeaguePlayer>[];
      final substitutes = <PremierLeaguePlayer>[];

      for (final playerId in selectedPlayerIds) {
        try {
          final player = await _service.getPlayerDetails(playerId);
          selectedPlayers.add(player);
        } catch (e) {
          print('[ERROR] Error loading player $playerId: $e');
        }
      }

      for (final playerId in substituteIds) {
        try {
          final player = await _service.getPlayerDetails(playerId);
          substitutes.add(player);
        } catch (e) {
          print('[ERROR] Error loading substitute $playerId: $e');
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

    final averagePoints = allPlayers.isNotEmpty
        ? totalFantasyPoints / allPlayers.length
        : 0.0;

    final sorted = List<PremierLeaguePlayer>.from(allPlayers)
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    final topPerformers = sorted.take(3).toList();

    // Calculate position distribution
    Map<String, int> positionCount = {};
    Map<String, double> positionScores = {};

    for (var player in allPlayers) {
      positionCount[player.position] =
          (positionCount[player.position] ?? 0) + 1;
      positionScores[player.position] =
          (positionScores[player.position] ?? 0.0) +
          player.totalPoints.toDouble();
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
        title: Text(
          'Manage Your Team',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Obx(() {
              try {
                if (_teamController.selected.isEmpty &&
                    _teamController.substitutes.isEmpty) {
                  return _buildNoTeamState();
                } else {
                  return Column(
                    children: [
                      // Custom TabBar with white background
                      Container(
                        color: Colors.white,
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            tabBarTheme: TabBarThemeData(
                              indicatorColor: AppTheme.primaryColor,
                              labelColor: AppTheme.primaryColor,
                              unselectedLabelColor: Colors.grey[600],
                              labelStyle: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              unselectedLabelStyle: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          child: TabBar(
                            controller: _tabController,
                            indicatorWeight: 3,
                            tabs: const [
                              Tab(
                                text: 'Overview',
                                icon: Icon(Icons.dashboard),
                              ),
                              Tab(text: 'Players', icon: Icon(Icons.people)),
                              Tab(text: 'Stats', icon: Icon(Icons.analytics)),
                            ],
                          ),
                        ),
                      ),
                      // TabBarView content
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildOverviewTab(),
                            _buildPlayersTab(),
                            _buildStatsTab(),
                          ],
                        ),
                      ),
                    ],
                  );
                }
              } catch (e) {
                print('[ERROR] Error accessing controllers: $e');
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Controllers Not Available',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.red[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Please restart the app to fix this issue',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.red[500],
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => Get.back(),
                        child: const Text('Go Back'),
                      ),
                    ],
                  ),
                );
              }
            }),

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
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[800],
              ),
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
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Refund all drafting points for selected players',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
                  ),
                  Text(
                    '• Permanently delete your team from Firebase',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
                  ),
                  Text(
                    '• Remove all player selections and statistics',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
                  ),
                  Text(
                    '• Clear your team formation and settings',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This action cannot be undone.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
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

      // Set deleting flag to prevent UI glitches
      setState(() {
        _isDeleting = true;
      });

      // Show loading indicator
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      // Delete the team
      final success = await _teamController.deleteGeneralFantasyTeam();

      // Close loading dialog immediately
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      if (success) {
        // Clear local UI state immediately to prevent glitches
        setState(() {
          _selectedPlayers.clear();
          _substitutes.clear();
          _teamStats.clear();
          _totalScore = 0.0;
          _teamName = 'My Team';
          _isDeleting = false; // Reset deleting flag
          _isLoading = false; // Ensure loading state is false after deletion
        });

        // Show success message
        Get.snackbar(
          'Team Deleted',
          'Your fantasy team has been deleted and drafting points refunded',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(milliseconds: 2000),
        );

        // Wait a moment for the snackbar to show, then navigate back
        await Future.delayed(const Duration(milliseconds: 300));
        Get.back(); // Go back to previous screen (likely home)
      } else {
        // Reset deleting flag on failure
        setState(() {
          _isDeleting = false;
        });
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

      // Reset deleting flag on error
      setState(() {
        _isDeleting = false;
        _isLoading = false; // Ensure loading state is false on error
      });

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
          Icon(Icons.sports_soccer, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No Team Created',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your fantasy team to start managing it',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey[500]),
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
          // Draft Status Card (if applicable)
          Obx(() {
            if (!_isDeleting &&
                _teamController.hasDraftTeam.value &&
                !_teamController.hasTeam.value) {
              return Column(
                children: [_buildDraftStatusCard(), const SizedBox(height: 16)],
              );
            }
            return const SizedBox.shrink();
          }),
          // Team Score Card (only show if there's a saved team)
          Obx(() {
            if (!_isDeleting && _teamController.hasTeam.value) {
              return Column(
                children: [
                  _buildTeamScoreCard(),
                  const SizedBox(height: 16),
                  // Formation Card
                  _buildFormationCard(),
                  const SizedBox(height: 16),
                  // Quick Actions
                  _buildQuickActionsCard(),
                ],
              );
            }
            return const SizedBox.shrink();
          }),
          // No Team State (when there's no team and no draft)
          Obx(() {
            if (_isDeleting ||
                (!_teamController.hasTeam.value &&
                    !_teamController.hasDraftTeam.value)) {
              return _buildNoTeamOverviewState();
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
    );
  }

  Widget _buildDraftStatusCard() {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _teamController.getDraftTeamInfo(),
      builder: (context, snapshot) {
        final draftInfo = snapshot.data;
        if (draftInfo == null) return const SizedBox.shrink();

        final playerCount = draftInfo['playerCount'] as int? ?? 0;
        final hasFormation = draftInfo['hasFormation'] as bool? ?? false;
        final hasCoach = draftInfo['hasCoach'] as bool? ?? false;
        final teamName = draftInfo['teamName'] as String? ?? 'Unknown Team';

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue.shade600, Colors.blue.shade700],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withOpacity(0.3),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with team name and status
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.sports_soccer,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Draft in Progress',
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            teamName,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Delete button
                    // IconButton(
                    //   onPressed: () => _showDeleteDraftDialog(),
                    //   icon: const Icon(
                    //     Icons.delete_outline,
                    //     color: Colors.white70,
                    //     size: 20,
                    //   ),
                    //   tooltip: 'Delete Draft',
                    //   style: IconButton.styleFrom(
                    //     backgroundColor: Colors.red.withOpacity(0.2),
                    //     shape: RoundedRectangleBorder(
                    //       borderRadius: BorderRadius.circular(8),
                    //     ),
                    //   ),
                    // ),
                  ],
                ),

                const SizedBox(height: 20),

                // Status grid
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildDraftStatusItem(
                          'Players',
                          '$playerCount/11',
                          playerCount == 11,
                          Icons.people,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 40,
                        color: Colors.white.withOpacity(0.3),
                      ),
                      Expanded(
                        child: _buildDraftStatusItem(
                          'Formation',
                          hasFormation ? 'Set' : 'Pending',
                          hasFormation,
                          Icons.sports_soccer,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 40,
                        color: Colors.white.withOpacity(0.3),
                      ),
                      Expanded(
                        child: _buildDraftStatusItem(
                          'Coach',
                          hasCoach ? 'Selected' : 'Pending',
                          hasCoach,
                          Icons.person,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _continueDraft(),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Continue Draft'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showDeleteDraftDialog(),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDraftStatusItem(
    String label,
    String value,
    bool isComplete,
    IconData icon,
  ) {
    return Column(
      children: [
        Icon(icon, color: isComplete ? Colors.white : Colors.white70, size: 20),
        const SizedBox(height: 8),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Colors.white70, fontSize: 12),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isComplete ? Colors.white : Colors.white70,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildNoTeamOverviewState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          Icon(Icons.sports_soccer_outlined, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No Team Created',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start building your fantasy team to begin competing',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              Get.to(() => const EPLTeamSelectionScreen());
            },
            icon: const Icon(Icons.add),
            label: const Text('Start Drafting'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _continueDraft() async {
    final draftInfo = await _teamController.getDraftTeamInfo();
    if (draftInfo != null) {
      final teamId = draftInfo['teamId'] as String?;
      final teamName = draftInfo['teamName'] as String?;

      if (teamId != null && teamName != null) {
        Get.to(
          () => TeamBuilderScreen(
            selectedTeamId: teamId,
            selectedTeamName: teamName,
            // bottomNavIndex: 1, // Team management index
          ),
        );
      }
    }
  }

  void _showDeleteDraftDialog() {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
            const SizedBox(width: 8),
            const Text('Delete Draft Team'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete your draft team?',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This action will:',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[700],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Refund all drafting points for selected players',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                  Text(
                    '• Delete all selected players and formation',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                  Text(
                    '• Remove coach selection and team settings',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This action cannot be undone.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Get.back(); // Close dialog first
              await _deleteDraftTeam();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteDraftTeam() async {
    try {
      // Set deleting flag to prevent UI glitches
      setState(() {
        _isDeleting = true;
      });

      // Show loading indicator
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      // Delete the draft team
      await _teamController.clearDraftTeam();

      // Close loading dialog immediately
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      // Clear local UI state immediately to prevent glitches
      setState(() {
        _selectedPlayers.clear();
        _substitutes.clear();
        _teamStats.clear();
        _totalScore = 0.0;
        _teamName = 'My Team';
        _isDeleting = false; // Reset deleting flag
        _isLoading = false; // Ensure loading state is false after deletion
      });

      // Show success message
      Get.snackbar(
        'Draft Deleted',
        'Your draft team has been deleted and drafting points refunded.',
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      // Close loading dialog if still open
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      // Reset deleting flag on error
      setState(() {
        _isDeleting = false;
        _isLoading = false; // Ensure loading state is false on error
      });

      // Show error message
      Get.snackbar(
        'Error',
        'Failed to delete draft team: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    }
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
              Icon(Icons.sports_soccer, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _teamName,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Total Team Score',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Text(
            _totalScore.toStringAsFixed(1),
            style: GoogleFonts.poppins(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatItem('Starting XI', _selectedPlayers.length.toString()),
              const SizedBox(width: 24),
              _buildStatItem('Substitutes', _substitutes.length.toString()),
              const SizedBox(width: 24),
              _buildStatItem(
                'Avg Score',
                (_teamStats['averageScore'] ?? 0.0).toStringAsFixed(1),
              ),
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
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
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
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  formation.description,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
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
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                    colorText: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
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
          Row(children: [Expanded(child: _buildDeleteButton())]),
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
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.red,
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
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: AppTheme.accentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.accentColor, size: 20),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTheme.accentColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayersTab() {
    return Obx(() {
      // Only show players if there's a saved team
      if (!_teamController.hasTeam.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.people, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No Team Players',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: Colors.grey[600]),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete your team draft to view players',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        );
      }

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
    });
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
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.accentColor,
            ),
          ),
          const Spacer(),
          Text(
            '$count players',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppTheme.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard(
    PremierLeaguePlayer player, {
    required bool isSubstitute,
  }) {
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
                errorBuilder: (context, error, stackTrace) =>
                    Icon(Icons.person, color: Colors.grey[400]),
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
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    if (isSubstitute)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'SUB',
                          style: GoogleFonts.poppins(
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
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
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
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: playerScore > 0
                    ? AppTheme.accentColor
                    : Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    return Obx(() {
      // Only show stats if there's a saved team
      if (!_teamController.hasTeam.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.sports_soccer, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No Team Stats Available',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: Colors.grey[600]),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete your team draft to view statistics',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        );
      }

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
    });
  }

  Widget _buildTeamOverviewStats() {
    return SizedBox(
      height: 200,
      child: Card(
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
                  Expanded(
                    child: Text(
                      'Team Statistics',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Total Points',
                        value: '${_teamStats['totalFantasyPoints'] ?? 0}',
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
                            '${(_teamStats['averagePoints'] ?? 0.0).toStringAsFixed(1)}',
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
                        value: '${_teamStats['totalPlayers'] ?? 0}',
                        icon: Icons.groups_2,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 12),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: Colors.grey[600],
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTopPerformersCard() {
    final topPerformers =
        _teamStats['topPerformers'] as List<PremierLeaguePlayer>? ?? [];

    return SizedBox(
      height: 280,
      child: Card(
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
                  Expanded(
                    child: Text(
                      'Top Performers',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: topPerformers.isNotEmpty
                    ? ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: topPerformers.length,
                        itemBuilder: (context, index) {
                          final player = topPerformers[index];
                          return _buildTopPerformerTile(index + 1, player);
                        },
                      )
                    : Center(
                        child: Text(
                          'No players with points yet',
                          style: GoogleFonts.poppins(
                            color: Colors.grey[600],
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
              ),
            ],
          ),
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
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Center(
              child: Text(
                '$position',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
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
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.grey[800],
                  ),
                ),
                Text(
                  '${player.teamShortName} • ${player.position}',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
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
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPositionDistributionCard() {
    final positionCount =
        _teamStats['positionCount'] as Map<String, int>? ?? {};

    return SizedBox(
      height: 220,
      child: Container(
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
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: positionCount.length,
                itemBuilder: (context, index) {
                  final entry = positionCount.entries.elementAt(index);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            entry.key,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[800],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: LinearProgressIndicator(
                            value: entry.value / 11.0,
                            backgroundColor: Colors.grey[200],
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          entry.value.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamPerformanceCard() {
    return SizedBox(
      height: 180,
      child: Container(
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
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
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
            ),
          ],
        ),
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
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppTheme.accentColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey[600],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
