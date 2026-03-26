import 'package:cloud_firestore/cloud_firestore.dart';
import '../../constants/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/team_controller.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/user_team_model.dart';
import '../../services/premier_league_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/football_pitch_widget.dart';
import '../../controllers/team_management_controller.dart';
import '../../routes/app_router.dart';
import '../../services/auth_service.dart';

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
          '[INFO] TeamPreview: Entering Controller Sync Mode (using TeamManagementController data)...',
        );

        final teamController = Get.find<TeamController>();
        bool synced = false;

        // CHOICE #1: Sync from TeamManagementController only if we are in View Mode (coming from Management)
        if (widget.isViewMode) {
          try {
            if (Get.isRegistered<TeamManagementController>()) {
              final managementController = Get.find<TeamManagementController>();

              // If management controller is loading, wait briefly for it to populate (up to 1s)
              int attempts = 0;
              while (managementController.isLoading.value && attempts < 2) {
                print(
                  '[INFO] TeamPreview: Waiting for TeamManagementController to load (attempt ${attempts + 1})...',
                );
                await Future.delayed(const Duration(milliseconds: 500));
                attempts++;
              }

              if (managementController.hasTeam.value &&
                  managementController.selectedPlayers.isNotEmpty) {
                print(
                  '[INFO] TeamPreview: Syncing from TeamManagementController...',
                );

                // Copy data directly
                teamController.teamName.value =
                    managementController.teamName.value;
                teamController.selected.assignAll(
                  managementController.selectedPlayers,
                );
                teamController.substitutes.assignAll(
                  managementController.substitutes,
                );
                teamController.selectedManagerName.value =
                    managementController.selectedManagerName.value;
                teamController.isViewMode.value = true;
                teamController.hasTeam.value = true;

                print(
                  '[SUCCESS] TeamPreview: Synced ${teamController.selected.length} players from Management Controller',
                );
                synced = true;

                // CRITICAL: Clear loading flags because we now have the data
                teamController.isTeamDataLoading.value = false;
                teamController.isPlayerDataLoading.value = false;
              } else {
                print(
                  '[WARNING] TeamPreview: TeamManagementController found but it has no team data.',
                );
              }
            } else {
              print(
                '[WARNING] TeamPreview: TeamManagementController not registered.',
              );
            }
          } catch (e) {
            print(
              '[ERROR] TeamPreview: Failed to sync from TeamManagementController: $e',
            );
          }
        } else {
          // If we are coming from the Builder (isViewMode = false), we already have the freshest data
          // in TeamController so don't sync/overwrite it. Just proceed.
          print(
            '[INFO] TeamPreview: Using existing TeamController data (Builder Mode).',
          );
          synced = true;
          teamController.isTeamDataLoading.value = false;
          teamController.isPlayerDataLoading.value = false;
        }

        if (!synced) {
          print(
            '[FINAL] TeamPreview: No data available for sync. Showing empty team.',
          );
          // If no data to sync, still clear flags so we show the "empty" state instead of a spinner
          teamController.isTeamDataLoading.value = false;
          teamController.isPlayerDataLoading.value = false;
        }
      }
    } catch (e) {
      print('[ERROR] TeamPreview: Error loading team data: $e');
    } finally {
      // Safety: Add a small delay to ensure GetX observes all state changes
      await Future.delayed(const Duration(milliseconds: 100));

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadTeamIntoController(
    TeamController teamController,
    UserTeam team,
  ) async {
    try {
      // Set loading state
      teamController.isPlayerDataLoading.value = true;

      // Load team name
      teamController.teamName.value = team.teamName;
      // Load formation
      teamController.selectedFormation.value = team.formation;
      // Load manager name with fallback
      if (team.managerName.isNotEmpty) {
        teamController.selectedManagerName.value = team.managerName;
      } else {
        final authService = Get.find<AuthService>();
        teamController.selectedManagerName.value =
            authService.user.value?.displayName ?? '';
      }

      // 1. Try to load from "Fast & Rich" source (teamManagementStats)
      final allPlayers = <PremierLeaguePlayer>[];
      bool loadedFromStats = false;

      /* 
         This mimics the logic from TeamManagementController:
         Try to get the comprehensive snapshot first.
      */
      try {
        if (team.userId.isNotEmpty && team.userId != 'unknown') {
          final statsDoc = await FirebaseFirestore.instance
              .collection(FirestoreCollections.teamManagementStats)
              .doc(team.userId)
              .get();

          if (statsDoc.exists) {
            print(
              '[SUCCESS] TeamPreview: Found teamManagementStats for user ${team.userId}',
            );
            final data = statsDoc.data()!;

            if (data.containsKey('managerName') &&
                data['managerName'] != null &&
                data['managerName'].toString().isNotEmpty) {
              teamController.selectedManagerName.value = data['managerName'];
            } else if (data.containsKey('coach') && data['coach'] != null) {
              // Legacy fallback
              try {
                final coachData = data['coach'];
                if (coachData is Map &&
                    coachData.containsKey('name') &&
                    coachData['name'] != null &&
                    coachData['name'].toString().isNotEmpty) {
                  teamController.selectedManagerName.value = coachData['name'];
                } else {
                  final authService = Get.find<AuthService>();
                  teamController.selectedManagerName.value =
                      authService.user.value?.displayName ?? '';
                }
              } catch (e) {
                print('[ERROR] TeamPreview: Failed to parse legacy coach: $e');
                final authService = Get.find<AuthService>();
                teamController.selectedManagerName.value =
                    authService.user.value?.displayName ?? '';
              }
            } else {
              final authService = Get.find<AuthService>();
              teamController.selectedManagerName.value =
                  authService.user.value?.displayName ?? '';
            }

            final playersData = List<Map<String, dynamic>>.from(
              data['playersData'] ?? [],
            );

            // Convert all players
            for (var pData in playersData) {
              allPlayers.add(
                _convertToPremierLeaguePlayerFromManagementData(pData),
              );
            }
            loadedFromStats = true;
          }
        }
      } catch (e) {
        print(
          '[WARN] TeamPreview: Failed to load from teamManagementStats: $e',
        );
        // Proceed to fallback
      }

      // 2. Fallback to "Standard Source" (APIService / Cache) if stats failed
      if (!loadedFromStats) {
        print('[INFO] TeamPreview: Falling back to individual ID fetching...');
        final service = Get.find<PremierLeagueService>();
        final allPlayerIds = [...team.selectedPlayers, ...team.substitutes];

        // Fetch players using the robust method that returns placeholders on failure
        final fetchedPlayers = await service.getPlayersByIds(allPlayerIds);
        allPlayers.addAll(fetchedPlayers);
      }

      // Create lookup map for fast access
      final playerMap = {for (var p in allPlayers) p.id: p};

      // Load selected players using the robust logic (placeholders if missing)
      if (team.selectedPlayers.isNotEmpty) {
        final selectedPlayers = team.selectedPlayers
            .map((id) => playerMap[id] ?? _createPlaceholderPlayer(id))
            .toList();
        teamController.selected.assignAll(selectedPlayers);
      }

      // Load substitutes
      if (team.substitutes.isNotEmpty) {
        final substitutePlayers = team.substitutes
            .map((id) => playerMap[id] ?? _createPlaceholderPlayer(id))
            .toList();
        teamController.substitutes.assignAll(substitutePlayers);
      }

      // Set current saved team
      teamController.currentSavedTeam.value = team;
      // Set view mode if team is complete
      teamController.isViewMode.value = team.isComplete;
      // Clear loading state
      teamController.isPlayerDataLoading.value = false;

      print(
        '[SUCCESS] TeamPreview: Team loaded into controller - ${teamController.selected.length} selected, ${teamController.substitutes.length} substitutes',
      );
    } catch (e) {
      print('[ERROR] TeamPreview: Error loading team into controller: $e');
      // Clear loading state on error
      teamController.isPlayerDataLoading.value = false;
    }
  }

  /// Convert player data from team management data to PremierLeaguePlayer model
  /// Copied from TeamManagementController for consistency
  PremierLeaguePlayer _convertToPremierLeaguePlayerFromManagementData(
    Map<String, dynamic> playerData,
  ) {
    // Bridge historical management data keys to PremierLeaguePlayer fromJson keys
    final mappedData = Map<String, dynamic>.from(playerData);
    if (!mappedData.containsKey('id') && mappedData.containsKey('playerId')) {
      mappedData['id'] = mappedData['playerId'];
    }
    if (!mappedData.containsKey('teamName') && mappedData.containsKey('team')) {
      mappedData['teamName'] = mappedData['team'];
    }

    return PremierLeaguePlayer.fromJson(mappedData);
  }

  /// Create a placeholder player for failed loads
  PremierLeaguePlayer _createPlaceholderPlayer(String id) {
    return PremierLeaguePlayer(
      id: id,
      name: 'Unknown Player',
      teamId: '',
      teamShortName: 'UNK',
      position: 'MID', // Default to MID to avoid layout issues
      age: 0,
      nationality: '',
      price: 0,
      photoUrl: '',
      teamName: 'Unknown',
      imageUrl: '',
      points: 0,
      stats: {},
    );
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
                ToastService.showError('Team name cannot be empty.');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TeamController team = Get.find<TeamController>();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'Team Preview',
        showSearch: false,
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
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.onError,
                          ),
                          child: team.isLoading.value
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Theme.of(context).colorScheme.surface,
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
        child:
            _isLoading ||
                team.isTeamDataLoading.value ||
                team.isPlayerDataLoading.value
            ? const Center(child: CircularProgressIndicator())
            : Obx(() {
                final teamController = team; // Alias for minimal code change
                // Only show "No data" when not loading and actually no data
                // Note: Checking selected.isNotEmpty OR substitutes.isNotEmpty to be safe
                if (teamController.selected.isEmpty &&
                    teamController.substitutes.isEmpty &&
                    !teamController.isPlayerDataLoading.value) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sports_soccer,
                          size: Responsive.isMobile(context)
                              ? 64
                              : Responsive.isTablet(context)
                              ? 72
                              : 64,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 2,
                        ),
                        Text(
                          'No players in your team yet',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 18,
                              tablet: 20,
                              desktop: 22,
                            ),
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: Responsive.responsiveSpacing(context)),
                        Text(
                          'Go to Team Builder to add players',
                          style: GoogleFonts.poppins(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey
                                : Colors.grey[500],
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 3,
                        ),
                        ElevatedButton.icon(
                          onPressed: () => Get.back(),
                          icon: Icon(
                            Icons.add,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          label: Text(
                            'Add Players',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 14,
                                tablet: 15,
                                desktop: 16,
                              ),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentColor,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              horizontal:
                                  Responsive.responsiveSpacing(context) * 3,
                              vertical:
                                  Responsive.responsiveSpacing(context) * 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Center(
                  child: SingleChildScrollView(
                    padding: Responsive.responsivePadding(context),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: Responsive.maxContentWidth(context),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _CoachSection(team: teamController),
                          SizedBox(
                            height: Responsive.responsiveSpacing(context) * 1.5,
                          ),
                          // Pitch container - preserve mobile design exactly, scale for tablet/desktop
                          Responsive.isMobile(context)
                              ? Container(
                                  // Mobile: preserve exact design from root file
                                  width: double.infinity,
                                  height: 450,
                                  child: FootballPitchWidget(
                                    players: teamController.selected,
                                    formation:
                                        teamController.selectedFormation.value,
                                    interactive: !widget.isViewMode,
                                    onPlayerTap: (player) {
                                      // Handle player tap - this will show the player details dialog
                                    },
                                    onPlayerSubstitute: (player) {
                                      // Handle player substitution - this will show substitution dialog
                                    },
                                  ),
                                )
                              : Center(
                                  child: Container(
                                    // Constrain external dimensions to prevent excessive size
                                    constraints: BoxConstraints(
                                      maxWidth: 800, // Max visual width
                                      maxHeight:
                                          700, // Reduced max visual height
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.contain,
                                      child: SizedBox(
                                        // Define the "ideal" structure reference dimensions
                                        // width 400 matches the mobile base width used for calculations
                                        // height 580 provides a slightly shorter/squatter aspect ratio for better fit
                                        width: 400,
                                        height: 580,
                                        child: FootballPitchWidget(
                                          players: teamController.selected,
                                          formation: teamController
                                              .selectedFormation
                                              .value,
                                          interactive: !widget.isViewMode,
                                          onPlayerTap: (player) {
                                            // Handle player tap - this will show the player details dialog
                                          },
                                          onPlayerSubstitute: (player) {
                                            // Handle player substitution - this will show substitution dialog
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                          SizedBox(
                            height: Responsive.responsiveSpacing(context) * 1.5,
                          ),
                          _PlayerList(team: teamController),
                          SizedBox(
                            height: Responsive.responsiveSpacing(context) * 3,
                          ),
                          _SubstitutesSection(team: teamController),
                          SizedBox(
                            height: Responsive.responsiveSpacing(context) * 3,
                          ),
                          Row(
                            children: [
                              // Only show Save Team button if not in view mode AND team is ready to save (11 + 5 subs)
                              if (!widget.isViewMode &&
                                  teamController.isReadyToSave) ...[
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () async {
                                      // Show team naming dialog if team name is default
                                      if (teamController.teamName.value ==
                                          'My Team') {
                                        final newTeamName =
                                            await _showTeamNamingDialog();
                                        if (newTeamName == null) {
                                          return; // User cancelled
                                        }
                                        teamController.setTeamName(newTeamName);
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
                                        final success = await teamController
                                            .saveGeneralFantasyTeam();

                                        // Close loading dialog
                                        Get.back();

                                        if (success) {
                                          // Show success message
                                          // ToastService.showSuccess(
                                          //   'Team "${teamController.teamName.value}" saved successfully!',
                                          // );

                                          // Wait a moment for the snackbar to show, then navigate to main screen with My Team tab
                                          await Future.delayed(
                                            const Duration(milliseconds: 300),
                                          );
                                          Get.offAllNamed(
                                            AppRoutes.teamManagement,
                                          ); // Navigate to MainScreen with My Team tab (mapping handled in router)
                                        } else {
                                          // Show error message
                                          ToastService.showError(
                                            'Failed to save team. Please try again.',
                                          );
                                        }
                                      } catch (e) {
                                        // Close loading dialog
                                        Get.back();

                                        ToastService.showError(
                                          'Failed to save team. Please try again.',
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
                              // Expanded(
                              //   child: ElevatedButton.icon(
                              //     onPressed: () {
                              //       // Create a UserTeam object from current team state
                              //       final userTeam =
                              //           _createUserTeamFromCurrentState(team);
                              //       Get.toNamed(
                              //         '/team-statistics',
                              //         arguments: {
                              //           'team': userTeam,
                              //           'leagueId': null, // General fantasy team
                              //         },
                              //       );
                              //     },
                              //     style: ElevatedButton.styleFrom(
                              //       backgroundColor: AppTheme.primaryColor,
                              //       foregroundColor: Colors.white,
                              //       padding: const EdgeInsets.symmetric(
                              //         horizontal: 32,
                              //         vertical: 16,
                              //       ),
                              //       shape: RoundedRectangleBorder(
                              //         borderRadius: BorderRadius.circular(25),
                              //       ),
                              //     ),
                              //     icon: const Icon(Icons.analytics),
                              //     label: const Text('View Statistics'),
                              //   ),
                              // ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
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
      final managerName = team.selectedManagerName.value;

      if (managerName.isEmpty || managerName == 'Unknown') {
        return Container(
          width: double.infinity,
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.blue.withOpacity(0.2)
                : Colors.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1),
          ),
          child: Row(
            children: [
              Icon(
                Icons.person,
                color: Colors.blue,
                size: Responsive.responsiveIconSize(context) + 4,
              ),
              SizedBox(width: Responsive.responsiveSpacing(context) * 1.5),
              Text(
                'Manager: Unknown',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 18,
                    tablet: 20,
                    desktop: 22,
                  ),
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
            ],
          ),
        );
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.orange.withOpacity(0.2)
              : Colors.orange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person, color: Colors.orange, size: 24),
                const SizedBox(width: 12),
                Text(
                  'Team Manager',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        managerName,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Formation: ${team.selectedFormation.value?.name ?? team.formationDisplay}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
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
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.purple.withOpacity(0.2)
                : Colors.purple.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.purple.withOpacity(0.3), width: 1),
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
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.purple.withOpacity(0.2)
              : Colors.purple.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.purple.withOpacity(0.3), width: 1),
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
                    color: Colors.purple.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${team.substitutes.length}/5',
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
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.purple.withOpacity(0.3),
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
                                    color: Colors.purple.withOpacity(0.3),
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
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                );
                                              },
                                        )
                                      : Container(
                                          color: Colors.grey[200],
                                          child: Icon(
                                            Icons.person,
                                            size: 20,
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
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
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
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
                                          ).withOpacity(0.1),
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
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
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
                                  player.formDisplay,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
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
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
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
              color: Theme.of(context).colorScheme.onSurface,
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
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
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
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          // Player avatar with fixed size
          SizedBox(
            width: 40,
            height: 40,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withOpacity(0.3), width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: player.fullPhotoUrl.isNotEmpty
                    ? Image.network(
                        player.fullPhotoUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[200],
                            child: Icon(
                              Icons.person,
                              size: 20,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          );
                        },
                      )
                    : Container(
                        color: Colors.grey[200],
                        child: Icon(
                          Icons.person,
                          size: 20,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                Text(
                  player.name,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        player.position,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      player.teamShortName,
                      style: GoogleFonts.poppins(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12, // Reduced to match sub
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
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
      ToastService.showWarning(
        'No substitute players available for position ${startingXIPlayer.position}.',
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
                subtitle: Text('${sub.teamShortName}'),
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
