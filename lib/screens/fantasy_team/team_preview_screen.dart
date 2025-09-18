import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/team_controller.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/user_team_model.dart';
import '../../models/formation_model.dart';
import '../../services/premier_league_service.dart';
import '../../theme/theme.dart';

class TeamPreviewScreen extends StatefulWidget {
  final bool isViewMode; // Whether this is viewing an already saved team

  const TeamPreviewScreen({super.key, this.isViewMode = false});

  @override
  State<TeamPreviewScreen> createState() => _TeamPreviewScreenState();
}

class _TeamPreviewScreenState extends State<TeamPreviewScreen> {
  bool _isLoading = true;
  UserTeam? _passedTeam;

  @override
  void initState() {
    super.initState();
    _loadTeamData();
  }

  Future<void> _loadTeamData() async {
    try {
      // Check if team data was passed as arguments
      final arguments = Get.arguments;
      if (arguments is UserTeam) {
        _passedTeam = arguments;
        print(
          '[REFRESHING] TeamPreview: Loading passed team data: "${_passedTeam!.teamName}"',
        );

        // Load the team data into the TeamController
        final teamController = Get.find<TeamController>();
        await _loadTeamIntoController(teamController, _passedTeam!);

        print('[SUCCESS] TeamPreview: Team data loaded successfully');
      } else {
        print(
          '[INFO] TeamPreview: No team data passed, using current TeamController state',
        );
      }
    } catch (e) {
      print('[ERROR] TeamPreview: Error loading team data: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadTeamIntoController(
    TeamController teamController,
    UserTeam team,
  ) async {
    try {
      // Load team name
      teamController.teamName.value = team.teamName;

      // Load formation
      teamController.selectedFormation.value = team.formation;

      // Load selected players
      if (team.selectedPlayers.isNotEmpty) {
        final service = Get.find<PremierLeagueService>();
        final allPlayers = await service.getAllPlayers();

        final selectedPlayers = allPlayers
            .where((p) => team.selectedPlayers.contains(p.id))
            .toList();

        teamController.selected.assignAll(selectedPlayers);
      }

      // Load substitutes
      if (team.substitutes.isNotEmpty) {
        final service = Get.find<PremierLeagueService>();
        final allPlayers = await service.getAllPlayers();

        final substitutePlayers = allPlayers
            .where((p) => team.substitutes.contains(p.id))
            .toList();

        teamController.substitutes.assignAll(substitutePlayers);
      }

      // Set current saved team
      teamController.currentSavedTeam.value = team;

      // Set view mode if team is complete
      teamController.isViewMode.value = team.isComplete;

      print(
        '[SUCCESS] TeamPreview: Team loaded into controller - ${teamController.selected.length} selected, ${teamController.substitutes.length} substitutes',
      );
    } catch (e) {
      print('[ERROR] TeamPreview: Error loading team into controller: $e');
    }
  }

  Future<String?> _showTeamNamingDialog() {
    final TextEditingController _teamNameController = TextEditingController();
    final TeamController team = Get.find<TeamController>();
    _teamNameController.text = team.teamName.value;

    return showDialog<String>(
      context: Get.context!,
      builder: (context) => AlertDialog(
        title: const Text('Team Name'),
        content: TextField(
          controller: _teamNameController,
          decoration: const InputDecoration(
            hintText: 'Enter your team name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newName = _teamNameController.text.trim();
              if (newName.isNotEmpty) {
                Navigator.of(context).pop(newName);
              } else {
                Get.snackbar(
                  'Invalid Name',
                  'Team name cannot be empty.',
                  snackPosition: SnackPosition.BOTTOM,
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  UserTeam _createUserTeamFromCurrentState(TeamController team) {
    final defaultFormation = Formation(
      id: 'default',
      name: '4-4-2',
      positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
      description: 'Default formation',
    );

    return UserTeam(
      userId: 'current_user_id', // Get from auth service
      leagueId: null, // null for general fantasy team
      teamName: team.teamName.value,
      formation: team.selectedFormation.value ?? defaultFormation,
      selectedPlayers: team.selected.map((p) => p.id).toList(),
      substitutes: team.substitutes.map((p) => p.id).toList(),
      captain: null, // TODO: Implement captain selection
      viceCaptain: null, // TODO: Implement vice-captain selection
      totalTeamValue: team.usedBudget,
      remainingBudget: team.remainingBudget,
      lastUpdatedAt: DateTime.now(),
      isComplete: team.isFormationComplete,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TeamController team = Get.find<TeamController>();

    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: Text(
          'Team Preview',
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
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () {
              if (team.selected.isNotEmpty) {
                Get.dialog(
                  AlertDialog(
                    title: const Text('Clear Team'),
                    content: const Text(
                      'Are you sure you want to remove all players?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Get.back(),
                        child: const Text('Cancel'),
                      ),
                      Obx(
                        () => ElevatedButton(
                          onPressed: team.isLoading.value
                              ? null
                              : () async {
                                  await team.clearTeam();
                                  if (Get.isDialogOpen == true) {
                                    Get.back();
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                          child: team.isLoading.value
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Text('Clear'),
                        ),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Obx(() {
                if (team.selected.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sports_soccer,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No players in your team yet',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Go to Team Builder to add players',
                          style: GoogleFonts.poppins(
                            color: Colors.grey[500],
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => Get.back(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add Players'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BudgetHeader(team: team),
                      const SizedBox(height: 24),
                      _CoachSection(team: team),
                      const SizedBox(height: 24),
                      _FootballPitch(team: team),
                      const SizedBox(height: 24),
                      _TeamStats(team: team),
                      const SizedBox(height: 24),
                      _PlayerList(team: team),
                      const SizedBox(height: 24),
                      _SubstitutesSection(team: team),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          // Only show Save Team button if not in view mode (i.e., when drafting)
                          if (!widget.isViewMode) ...[
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  // Check if team formation is complete before proceeding
                                  if (!team.isFormationComplete) {
                                    Get.snackbar(
                                      'Incomplete Team',
                                      'Please complete your team formation (11 players required) before saving.',
                                      backgroundColor: Colors.red,
                                      colorText: Colors.white,
                                      duration: const Duration(
                                        milliseconds: 1500,
                                      ),
                                    );
                                    return;
                                  }

                                  // Show team naming dialog if team name is default
                                  if (team.teamName.value == 'My Team') {
                                    final newTeamName =
                                        await _showTeamNamingDialog();
                                    if (newTeamName == null) {
                                      return; // User cancelled
                                    }
                                    team.setTeamName(newTeamName);
                                  }

                                  try {
                                    // Show loading indicator
                                    Get.dialog(
                                      const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                      barrierDismissible: false,
                                    );

                                    // Save the general fantasy team
                                    final success = await team
                                        .saveGeneralFantasyTeam();

                                    // Close loading dialog
                                    Get.back();

                                    if (success) {
                                      // Show success message
                                      Get.snackbar(
                                        'Success',
                                        'Team "${team.teamName.value}" saved successfully!',
                                        backgroundColor: Colors.green,
                                        colorText: Colors.white,
                                        duration: const Duration(
                                          milliseconds: 1500,
                                        ),
                                      );

                                      // Wait a moment for the snackbar to show, then navigate to team management
                                      await Future.delayed(
                                        const Duration(milliseconds: 300),
                                      );
                                      Get.offNamed(
                                        '/team-management',
                                      ); // Navigate to team management screen
                                    } else {
                                      // Show error message
                                      Get.snackbar(
                                        'Error',
                                        'Failed to save team. Please try again.',
                                        backgroundColor: Colors.red,
                                        colorText: Colors.white,
                                        duration: const Duration(
                                          milliseconds: 1500,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    // Close loading dialog
                                    Get.back();

                                    Get.snackbar(
                                      'Error',
                                      'Failed to save team: $e',
                                      backgroundColor: Colors.red,
                                      colorText: Colors.white,
                                      duration: const Duration(
                                        milliseconds: 1500,
                                      ),
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.accentColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                icon: const Icon(Icons.save),
                                label: const Text('Save Team'),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          // View Statistics button (always shown)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                // Create a UserTeam object from current team state
                                final userTeam =
                                    _createUserTeamFromCurrentState(team);
                                Get.toNamed(
                                  '/team-statistics',
                                  arguments: {
                                    'team': userTeam,
                                    'leagueId': null, // General fantasy team
                                  },
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 32,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              icon: const Icon(Icons.analytics),
                              label: const Text('View Statistics'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
      ),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  final TeamController team;
  const _BudgetHeader({required this.team});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.accentColor],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Team Points Budget',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${team.selected.length}/11',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Budget metrics row
          Row(
            children: [
              Expanded(
                child: _BudgetMetricCard(
                  label: 'Used Points',
                  value: team.usedBudgetDisplay,
                  icon: Icons.trending_up,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _BudgetMetricCard(
                  label: 'Remaining Points',
                  value: team.remainingBudgetDisplay,
                  icon: Icons.trending_down,
                  color: Colors.white,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: team.usedBudgetPercent,
              backgroundColor: Colors.white.withOpacity(0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 10,
            ),
          ),

          const SizedBox(height: 16),

          // Team info row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Formation
              if (team.selected.isNotEmpty)
                Row(
                  children: [
                    Icon(Icons.sports_soccer, color: Colors.white70, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Formation: ${team.selectedFormation.value?.name ?? team.formationDisplay}',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

              // Budget status
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: team.budgetStatusColor.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  team.budgetStatus,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          // Average score
          if (team.selected.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.stars, color: Colors.white70, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Average Points: ${team.averagePlayerPoints.toStringAsFixed(1)}',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// Budget metric card widget
class _BudgetMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _BudgetMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              color: color.withOpacity(0.8),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoachSection extends StatelessWidget {
  final TeamController team;
  const _CoachSection({required this.team});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final coach = team.currentCoach;

      if (coach == null) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.orange.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.person, color: Colors.orange, size: 24),
              const SizedBox(width: 12),
              Text(
                'No Coach Selected',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
            ],
          ),
        );
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.orange.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person, color: Colors.orange, size: 24),
                const SizedBox(width: 12),
                Text(
                  'Team Coach',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        coach.name,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${coach.teamName} • ${coach.style} Style',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${coach.ratingDisplay}★',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange[700],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      coach.pointsDisplay,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

class _SubstitutesSection extends StatelessWidget {
  final TeamController team;
  const _SubstitutesSection({required this.team});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (team.substitutes.isEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.purple.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.purple.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.swap_horiz, color: Colors.purple, size: 24),
              const SizedBox(width: 12),
              Text(
                'No Substitutes',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple,
                ),
              ),
            ],
          ),
        );
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.purple.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.purple.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.swap_horiz, color: Colors.purple, size: 24),
                const SizedBox(width: 12),
                Text(
                  'Substitutes',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.purple.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${team.substitutes.length}/3',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.purple[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...team.substitutes
                .map(
                  (player) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.purple.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top row with avatar, player info, and stats
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Player avatar with fixed size
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.purple.withValues(alpha: 0.3),
                                    width: 2,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: player.fullPhotoUrl.isNotEmpty
                                      ? Image.network(
                                          player.fullPhotoUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) {
                                                return Container(
                                                  color: Colors.grey[200],
                                                  child: Icon(
                                                    Icons.person,
                                                    size: 20,
                                                    color: Colors.grey[600],
                                                  ),
                                                );
                                              },
                                        )
                                      : Container(
                                          color: Colors.grey[200],
                                          child: Icon(
                                            Icons.person,
                                            size: 20,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Player name with horizontal layout and overflow handling
                                  Text(
                                    player.name,
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  // Position and team info in a more compact horizontal layout
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _getPositionColor(
                                            player.position,
                                          ).withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          player.position,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _getPositionColor(
                                              player.position,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        player.teamShortName,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.w500,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Stats column
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  player.pointsDisplay,
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.purple[700],
                                  ),
                                  textAlign: TextAlign.end,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  player.formDisplay,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.end,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Bottom row with action buttons in horizontal layout
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // Promote to Starting XI button
                            Expanded(
                              child: SizedBox(
                                height: 32,
                                child: ElevatedButton(
                                  onPressed: () => team.substitutePlayer(
                                    player.id,
                                    toStartingXI: true,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: Text(
                                    'Promote',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Remove from substitutes button
                            Expanded(
                              child: SizedBox(
                                height: 32,
                                child: ElevatedButton(
                                  onPressed: () =>
                                      team.removeSubstitute(player.id),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: Text(
                                    'Remove',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ],
        ),
      );
    });
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange;
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _FootballPitch extends StatelessWidget {
  final TeamController team;
  const _FootballPitch({required this.team});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 450,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // Real football pitch image
            Image.asset(
              'lib/assets/images/pitch/pitch.jpg',
              width: double.infinity,
              height: 450,
              fit: BoxFit.cover,
            ),

            // Players positioned on pitch
            ..._getPositionedPlayers(),
          ],
        ),
      ),
    );
  }

  List<Widget> _getPositionedPlayers() {
    final players = team.selected;
    if (players.isEmpty) return [];

    final positionedPlayers = <Widget>[];

    // Get formation from team controller
    final formation = team.selectedFormation.value;
    if (formation == null) return [];

    // Group players by position
    final gkPlayers = players.where((p) => p.position == 'GK').toList();
    final defPlayers = players.where((p) => p.position == 'DEF').toList();
    final midPlayers = players.where((p) => p.position == 'MID').toList();
    final fwdPlayers = players.where((p) => p.position == 'FWD').toList();

    // Goalkeeper - positioned in goal area (top center)
    if (gkPlayers.isNotEmpty) {
      positionedPlayers.add(
        _PlayerOnPitch(
          player: gkPlayers.first,
          position: const Offset(0.5, 0.08), // Center, near top
        ),
      );
    }

    // Defenders - defensive line
    if (defPlayers.isNotEmpty) {
      final defCount = defPlayers.length;
      if (defCount == 1) {
        // Single defender - center back
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[0],
            position: const Offset(0.5, 0.25),
          ),
        );
      } else if (defCount == 2) {
        // Two defenders - left and right center back
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[0],
            position: const Offset(0.35, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[1],
            position: const Offset(0.65, 0.25),
          ),
        );
      } else if (defCount == 3) {
        // Three defenders - left, center, right
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[0],
            position: const Offset(0.25, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[1],
            position: const Offset(0.5, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[2],
            position: const Offset(0.75, 0.25),
          ),
        );
      } else if (defCount == 4) {
        // Four defenders - left back, left center, right center, right back
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[0],
            position: const Offset(0.2, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[1],
            position: const Offset(0.4, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[2],
            position: const Offset(0.6, 0.25),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: defPlayers[3],
            position: const Offset(0.8, 0.25),
          ),
        );
      } else if (defCount == 5) {
        // Five defenders - spread across defensive line
        for (int i = 0; i < defCount; i++) {
          final x = 0.15 + (i * 0.7 / (defCount - 1));
          positionedPlayers.add(
            _PlayerOnPitch(player: defPlayers[i], position: Offset(x, 0.25)),
          );
        }
      }
    }

    // Midfielders - midfield line
    if (midPlayers.isNotEmpty) {
      final midCount = midPlayers.length;
      if (midCount == 1) {
        // Single midfielder - center mid
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[0],
            position: const Offset(0.5, 0.5),
          ),
        );
      } else if (midCount == 2) {
        // Two midfielders - left and right
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[0],
            position: const Offset(0.35, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[1],
            position: const Offset(0.65, 0.5),
          ),
        );
      } else if (midCount == 3) {
        // Three midfielders - left, center, right
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[0],
            position: const Offset(0.25, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[1],
            position: const Offset(0.5, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[2],
            position: const Offset(0.75, 0.5),
          ),
        );
      } else if (midCount == 4) {
        // Four midfielders - diamond or flat formation
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[0],
            position: const Offset(0.25, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[1],
            position: const Offset(0.4, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[2],
            position: const Offset(0.6, 0.5),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: midPlayers[3],
            position: const Offset(0.75, 0.5),
          ),
        );
      } else if (midCount == 5) {
        // Five midfielders - spread across midfield
        for (int i = 0; i < midCount; i++) {
          final x = 0.15 + (i * 0.7 / (midCount - 1));
          positionedPlayers.add(
            _PlayerOnPitch(player: midPlayers[i], position: Offset(x, 0.5)),
          );
        }
      }
    }

    // Forwards - attacking line
    if (fwdPlayers.isNotEmpty) {
      final fwdCount = fwdPlayers.length;
      if (fwdCount == 1) {
        // Single forward - center forward
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[0],
            position: const Offset(0.5, 0.75),
          ),
        );
      } else if (fwdCount == 2) {
        // Two forwards - left and right striker
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[0],
            position: const Offset(0.35, 0.75),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[1],
            position: const Offset(0.65, 0.75),
          ),
        );
      } else if (fwdCount == 3) {
        // Three forwards - left, center, right
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[0],
            position: const Offset(0.25, 0.75),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[1],
            position: const Offset(0.5, 0.75),
          ),
        );
        positionedPlayers.add(
          _PlayerOnPitch(
            player: fwdPlayers[2],
            position: const Offset(0.75, 0.75),
          ),
        );
      } else if (fwdCount == 4) {
        // Four forwards - spread across attacking line
        for (int i = 0; i < fwdCount; i++) {
          final x = 0.15 + (i * 0.7 / (fwdCount - 1));
          positionedPlayers.add(
            _PlayerOnPitch(player: fwdPlayers[i], position: Offset(x, 0.75)),
          );
        }
      }
    }

    return positionedPlayers;
  }
}

class _PlayerOnPitch extends StatelessWidget {
  final PremierLeaguePlayer player;
  final Offset position;

  const _PlayerOnPitch({required this.player, required this.position});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx * MediaQuery.of(context).size.width - 25,
      top: position.dy * 450 - 25,
      child: GestureDetector(
        onTap: () => _showPlayerDetails(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Player name above the circle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                player.name,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 4),
            // Player circle with initials
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: _getPositionColor(player.position),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Center(
                child: Text(
                  player.name.split(' ').map((n) => n[0]).join(''),
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange;
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _showPlayerDetails(BuildContext context) {
    Get.dialog(
      AlertDialog(
        title: Text(player.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Position: ${player.positionDisplay}'),
            Text('Team: ${player.teamName}'),
            Text('Age: ${player.age}'),
            Text('Price: \$${player.price.toStringAsFixed(0)}'),
            Text('Cost: ${player.points} points'),
            Text('Form: ${player.formDisplay}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
          // Substitute button
          ElevatedButton(
            onPressed: () {
              // First dismiss the dialog
              Get.back();
              // Then show substitution dialog
              _showSubstitutionDialog(context, player);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Substitute'),
          ),
          // Remove from team button
          ElevatedButton(
            onPressed: () {
              // First dismiss the dialog
              Get.back();
              // Then remove the player
              Get.find<TeamController>().removePlayer(player.id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showSubstitutionDialog(
    BuildContext context,
    PremierLeaguePlayer startingXIPlayer,
  ) {
    final teamController = Get.find<TeamController>();
    final availableSubstitutes = teamController.substitutes
        .where((sub) => sub.position == startingXIPlayer.position)
        .toList();

    if (availableSubstitutes.isEmpty) {
      Get.snackbar(
        'No Substitutes Available',
        'No substitute players available for position ${startingXIPlayer.position}.',
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    Get.dialog(
      AlertDialog(
        title: Text(
          'Substitute ${startingXIPlayer.name}',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose a substitute for position ${startingXIPlayer.position}:',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            ...availableSubstitutes.map(
              (sub) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: _getPositionColor(
                    sub.position,
                  ).withOpacity(0.1),
                  child: Text(
                    sub.name.split(' ').map((n) => n[0]).join(''),
                    style: GoogleFonts.poppins(
                      color: _getPositionColor(sub.position),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                title: Text(sub.name),
                subtitle: Text('${sub.teamShortName} • ${sub.pointsDisplay}'),
                trailing: Text(
                  '${sub.totalPoints} pts',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                onTap: () {
                  Get.back();
                  teamController.performSubstitution(
                    startingXIPlayer.id,
                    sub.id,
                  );
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        ],
      ),
    );
  }
}

class _TeamStats extends StatelessWidget {
  final TeamController team;
  const _TeamStats({required this.team});

  @override
  Widget build(BuildContext context) {
    final players = team.selected;
    if (players.isEmpty) return const SizedBox.shrink();

    final avgPoints =
        players.map((p) => p.points).reduce((a, b) => a + b) / players.length;
    final totalPoints = players.map((p) => p.points).reduce((a, b) => a + b);
    final avgForm =
        players.map((p) => p.form).reduce((a, b) => a + b) / players.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics, color: AppTheme.primaryColor, size: 24),
              const SizedBox(width: 12),
              Text(
                'Team Statistics',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Average Points',
                  value: '${avgPoints.toStringAsFixed(1)}',
                  icon: Icons.stars,
                  color: Colors.purple,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatCard(
                  title: 'Total Points',
                  value: '$totalPoints',
                  icon: Icons.emoji_events,
                  color: Colors.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Average Form',
                  value: '${avgForm.toStringAsFixed(1)}',
                  icon: Icons.trending_up,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatCard(
                  title: 'Team Size',
                  value: '${team.totalTeamSize}/14',
                  icon: Icons.people,
                  color: Colors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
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
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: color.withOpacity(0.8),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PlayerList extends StatelessWidget {
  final TeamController team;
  const _PlayerList({required this.team});

  @override
  Widget build(BuildContext context) {
    final players = team.selected;
    if (players.isEmpty) return const SizedBox.shrink();

    final groupedPlayers = <String, List<PremierLeaguePlayer>>{};
    for (final player in players) {
      groupedPlayers.putIfAbsent(player.position, () => []).add(player);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Squad List',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 20),
          ...groupedPlayers.entries.map(
            (entry) => _PositionSection(
              title: entry.key,
              players: entry.value,
              team: team,
              onRemove: (player) => team.removePlayer(player.id),
            ),
          ),
        ],
      ),
    );
  }
}

class _PositionSection extends StatelessWidget {
  final String title;
  final List<PremierLeaguePlayer> players;
  final TeamController team;
  final Function(PremierLeaguePlayer) onRemove;

  const _PositionSection({
    required this.title,
    required this.players,
    required this.team,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _getPositionColor(title).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: _getPositionColor(title),
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '(${players.length})',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        ...players.map(
          (player) =>
              _PlayerTile(player: player, onRemove: () => onRemove(player)),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange;
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _PlayerTile extends StatelessWidget {
  final PremierLeaguePlayer player;
  final VoidCallback onRemove;

  const _PlayerTile({required this.player, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final color = _getPositionColor(player.position);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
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
                  fontSize: 12,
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
                  player.teamShortName,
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
          const SizedBox(width: 8),
          // Action buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Substitute button
              IconButton(
                icon: const Icon(
                  Icons.swap_horiz,
                  color: Colors.blue,
                  size: 18,
                ),
                onPressed: () {
                  _showSubstitutionDialog(context, player);
                },
                tooltip: 'Substitute player',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              // Remove from team button
              IconButton(
                icon: const Icon(
                  Icons.remove_circle,
                  color: Colors.red,
                  size: 18,
                ),
                onPressed: onRemove,
                tooltip: 'Remove player',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange; // Match header colors
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _showSubstitutionDialog(
    BuildContext context,
    PremierLeaguePlayer startingXIPlayer,
  ) {
    final teamController = Get.find<TeamController>();
    final availableSubstitutes = teamController.substitutes
        .where((sub) => sub.position == startingXIPlayer.position)
        .toList();

    if (availableSubstitutes.isEmpty) {
      Get.snackbar(
        'No Substitutes Available',
        'No substitute players available for position ${startingXIPlayer.position}.',
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    Get.dialog(
      AlertDialog(
        title: Text(
          'Substitute ${startingXIPlayer.name}',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose a substitute for position ${startingXIPlayer.position}:',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            ...availableSubstitutes.map(
              (sub) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: _getPositionColor(
                    sub.position,
                  ).withOpacity(0.1),
                  child: Text(
                    sub.name.split(' ').map((n) => n[0]).join(''),
                    style: GoogleFonts.poppins(
                      color: _getPositionColor(sub.position),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                title: Text(sub.name),
                subtitle: Text('${sub.teamShortName} • ${sub.pointsDisplay}'),
                trailing: Text(
                  '${sub.totalPoints} pts',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                onTap: () {
                  Get.back();
                  teamController.performSubstitution(
                    startingXIPlayer.id,
                    sub.id,
                  );
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        ],
      ),
    );
  }
}
