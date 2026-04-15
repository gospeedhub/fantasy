import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shimmer/shimmer.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/formation_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/team_buildbudget_model.dart'; // For ScoringSystem
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/team_management_controller.dart';
import '../../routes/app_router.dart';
import '../../controllers/home_controller.dart';
import '../../services/direct_firestore_service.dart';
import '../../services/activity_tracking_service.dart';
import '../../services/toast_service.dart';
import 'team_preview_screen.dart';
import '../../widgets/main_app_bar.dart';

class TeamBuilderScreen extends StatefulWidget {
  final String? leagueId;
  final String? selectedTeamId;
  final String? selectedTeamName;
  final String? managerName;
  final int? bottomNavIndex;

  const TeamBuilderScreen({
    super.key,
    this.leagueId,
    this.selectedTeamId,
    this.selectedTeamName,
    this.managerName,
    this.bottomNavIndex,
  });

  @override
  State<TeamBuilderScreen> createState() => _TeamBuilderScreenState();
}

class _TeamBuilderScreenState extends State<TeamBuilderScreen>
    with TickerProviderStateMixin {
  final DirectFirestoreService _firestoreService =
      Get.find<DirectFirestoreService>();
  final TeamController _teamController = Get.find<TeamController>();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  List<Formation> _formations = [];
  Formation? _selectedFormation;
  List<PremierLeaguePlayer> _availablePlayers = [];
  List<String> _teamNames = ['All Teams'];
  bool _isLoading = true;
  String _positionFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  bool _showSearch = false;
  bool _showFilters = false;
  String _teamFilter = 'All Teams';
  bool _showHiddenPlayers = false; // Default: Auto-hide ineligible players
  Formation? _pendingFormation;
  Map<String, int> _positionOverflow = <String, int>{};
  bool _isConflictEditMode = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _loadData();

    // Track team builder screen view and check welcome back conditions
    Get.find<ActivityTrackingService>().trackScreenViewWithWelcomeBack(
      'team_builder',
      context,
    );
  }

  @override
  void dispose() {
    _autoSaveDraftOnExit();
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Auto-save draft when user leaves team builder without saving
  /// This ensures the draft state is preserved and immediately visible on home screen
  Future<void> _autoSaveDraftOnExit() async {
    try {
      // Check if user has made any changes (players, formation, coach, team selection)
      final hasChanges =
          _teamController.selected.isNotEmpty ||
          _teamController.substitutes.isNotEmpty ||
          _teamController.selectedFormation.value != null ||
          _teamController.selectedManagerName.value.isNotEmpty ||
          _teamController.selectedTeamId.value != null;

      if (hasChanges) {
        print('[INFO] Team builder: Auto-saving draft on exit...');

        // Auto-save the draft team
        await _teamController.autoSaveDraftTeam();

        // Force refresh team state to ensure home screen shows draft state immediately
        await _teamController.forceRefresh();

        // Also refresh home controller to update team card immediately
        try {
          final homeController = Get.find<HomeController>();
          homeController.refreshTeamConfig();
        } catch (e) {
          print('[WARNING] Could not refresh home controller: $e');
        }

        print(
          '[SUCCESS] Team builder: Draft auto-saved and state refreshed on exit',
        );
      } else {
        print('[INFO] Team builder: No changes detected, skipping auto-save');
      }
    } catch (e) {
      print('[ERROR] Team builder: Error auto-saving draft on exit: $e');
    }
  }

  Future<void> _loadData() async {
    try {
      // Initialize API-Football configuration
      await ApiFootballConfigService.initialize();

      // Initialize enhanced service
      await EnhancedPremierLeagueService.initialize();

      await _teamController.initializeDraftTeam();
      bool hasDraftToRestore = _teamController.hasDraftTeam.value;

      bool teamChanged = false;
      if (widget.selectedTeamId != null) {
        teamChanged = await _teamController.handleTeamChange(
          widget.selectedTeamId!,
        );
        if (teamChanged) {
          hasDraftToRestore = false;
        }
      }

      if (widget.selectedTeamId != null && !hasDraftToRestore) {
        _teamController.clearTeamForNewSelection();
        _teamController.setSelectedTeam(widget.selectedTeamId!);
        debugPrint(
          '[SUCCESS] TeamBuilderScreen: Cleared team controller for new team selection',
        );
      }

      // Fetch players from Firestore
      var playersMap = await _firestoreService.getAllPlayers();

      // Convert to PremierLeaguePlayer models
      var players = playersMap
          .map((p) => PremierLeaguePlayer.fromJson(p))
          .toList();

      // Sync TeamController's players with the latest rich data to fix missing TBD names
      _teamController.syncPlayersWithLatestData(players);

      // Fallback to service if Firestore returns empty (safety net)
      if (players.isEmpty) {
        print(
          '[WARNING] Firestore returned no players. Backend fallback disabled by policy.',
        );
        // players = await _service.getAllPlayers(); // DISABLED: Strict Firestore Only
      }

      // Ensure formations exist in Firestore
      await _firestoreService.checkAndSeedFormations();

      // Fetch formations from Firestore
      var formationsMap = await _firestoreService.getFormations();

      // Convert to Formation models
      var formations = formationsMap.map((f) => Formation.fromJson(f)).toList();

      // Fallback to service if Firestore returns empty (safety net)
      if (formations.isEmpty) {
        // formations = await _service.getFormations(); // DISABLED: Strict Firestore Only
        print(
          '[WARNING] Firestore returned no formations. Backend fallback disabled.',
        );
      }

      // Extract unique team names for the filter
      final teamNames = players.map((p) => p.teamName).toSet().toList()..sort();
      final allTeamNames = ['All Teams', ...teamNames];

      if (widget.selectedTeamId != null) {
        // If coming from legacy selection (or if we re-enable it), default filter to that team
        // We'll need to match the ID to Name, or just pass Name.
        // For now, let's just show all.
      }

      setState(() {
        _formations = formations;
        _availablePlayers = players;
        _teamNames = allTeamNames;
        _isLoading = false;

        if (hasDraftToRestore) {
          // Find matching formation object from formations list to ensure consistency
          final controllerFormation = _teamController.selectedFormation.value;
          try {
            _selectedFormation = formations.firstWhere(
              (f) => f.name == controllerFormation?.name,
            );
          } catch (e) {
            _selectedFormation = formations.isNotEmpty
                ? formations.first
                : null;
          }
          debugPrint('[SUCCESS] TeamBuilderScreen: Restored draft team state');
        } else {
          // Default to 4-4-2 or 4-3-3 if available, otherwise first
          if (formations.isNotEmpty) {
            _selectedFormation = formations.firstWhere(
              (f) => f.name == '4-4-2',
              orElse: () => formations.firstWhere(
                (f) => f.name == '4-3-3',
                orElse: () => formations.first,
              ),
            );
          } else {
            _selectedFormation = null;
          }

          if (widget.selectedTeamName != null) {
            _teamController.teamName.value = widget.selectedTeamName!;
          }
          if (widget.managerName != null) {
            _teamController.selectedManagerName.value = widget.managerName!;
          }
          if (_selectedFormation != null) {
            _teamController.selectFormation(_selectedFormation!);
          }
          if (widget.selectedTeamId != null) {
            _teamController.setSelectedTeam(widget.selectedTeamId!);
          }
        }
      });

      _animationController.forward();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      // Get.snackbar(
      //   'Error',
      //   'Failed to load data: $e',
      //   backgroundColor: Colors.red,
      //   colorText: Theme.of(context).colorScheme.onPrimary,
      // );
    }
  }

  Map<String, int> _computePositionOverflow(Formation formation) {
    final currentCounts = <String, int>{
      'GK': _teamController.selected.where((p) => p.position == 'GK').length,
      'DEF': _teamController.selected.where((p) => p.position == 'DEF').length,
      'MID': _teamController.selected.where((p) => p.position == 'MID').length,
      'FWD': _teamController.selected.where((p) => p.position == 'FWD').length,
    };

    final overflow = <String, int>{};
    for (final entry in formation.positions.entries) {
      final current = currentCounts[entry.key] ?? 0;
      final extra = current - entry.value;
      if (extra > 0) {
        overflow[entry.key] = extra;
      }
    }
    return overflow;
  }

  String _buildOverflowInstruction(Map<String, int> overflow) {
    if (overflow.isEmpty) return '';
    final orderedPositions = ['GK', 'DEF', 'MID', 'FWD'];
    final parts = <String>[];
    for (final position in orderedPositions) {
      final count = overflow[position];
      if (count != null && count > 0) {
        parts.add('remove $count ${position.toLowerCase()}');
      }
    }
    if (parts.isEmpty) return '';
    return '${parts.join(' and ')} to meet the position limit';
  }

  String _getFirstConflictingPosition(Map<String, int> overflow) {
    final orderedPositions = ['GK', 'DEF', 'MID', 'FWD'];
    for (final position in orderedPositions) {
      if ((overflow[position] ?? 0) > 0) {
        return position;
      }
    }
    return 'All';
  }

  void _startConflictEditMode(Formation formation, Map<String, int> overflow) {
    setState(() {
      _pendingFormation = formation;
      _positionOverflow = Map<String, int>.from(overflow);
      _isConflictEditMode = true;
      _showSearch = false;
      _showFilters = true;
      _teamFilter = 'All Teams';
      _searchController.clear();
      _positionFilter = _getFirstConflictingPosition(overflow);
    });
  }

  void _exitConflictEditMode() {
    setState(() {
      _isConflictEditMode = false;
      _pendingFormation = null;
      _positionOverflow = <String, int>{};
      _positionFilter = 'All';
      _showFilters = false;
    });
  }

  Future<void> _onConflictPlayerRemoved() async {
    if (!_isConflictEditMode || _pendingFormation == null) return;

    final latestOverflow = _computePositionOverflow(_pendingFormation!);
    if (!mounted) return;

    if (latestOverflow.isEmpty) {
      final formationToReview = _pendingFormation!;
      setState(() {
        _isConflictEditMode = false;
        _positionOverflow = <String, int>{};
        _positionFilter = 'All';
        _showFilters = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showFormationDialog(initialFormation: formationToReview);
        }
      });
      return;
    }

    setState(() {
      _positionOverflow = latestOverflow;
      if (!_positionOverflow.containsKey(_positionFilter)) {
        _positionFilter = _getFirstConflictingPosition(_positionOverflow);
      }
    });
  }

  List<PremierLeaguePlayer> get _filteredPlayers {
    final searchLower = _searchController.text.toLowerCase();

    if (_isConflictEditMode && _positionOverflow.isNotEmpty) {
      final conflictingPositions = _positionOverflow.keys.toSet();
      return _availablePlayers.where((player) {
        return _teamController.isInTeam(player.id) &&
            conflictingPositions.contains(player.position);
      }).toList();
    }

    // Cache limits to avoid O(N*M) recalculations for 600+ players
    final Set<String> fullTeams = {};
    final Set<String> fullPositions = {};
    final Set<String> inTeamPlayerIds = {};

    if (!_showHiddenPlayers) {
      final isPhase1 = _teamController.selected.length < 11;

      // 1. Cache players already in team and calculate team counts
      final Map<String, int> teamCounts = {};

      for (final p in _teamController.selected) {
        inTeamPlayerIds.add(p.id);
        teamCounts[p.teamId] = (teamCounts[p.teamId] ?? 0) + 1;
      }
      for (final p in _teamController.substitutes) {
        inTeamPlayerIds.add(p.id);
        teamCounts[p.teamId] = (teamCounts[p.teamId] ?? 0) + 1;
      }

      // 2. Cache full teams
      for (final entry in teamCounts.entries) {
        if (entry.value >= 3) {
          fullTeams.add(entry.key);
        }
      }

      // 3. Cache full positions
      final positions = ['GK', 'DEF', 'MID', 'FWD'];
      for (final pos in positions) {
        if (isPhase1) {
          if (_teamController.isFormationPositionFull(pos)) {
            fullPositions.add(pos);
          }
        } else {
          if (_teamController.isSquadPositionFull(pos)) {
            fullPositions.add(pos);
          }
        }
      }
    }

    bool matchesPlayerSearch(PremierLeaguePlayer player) {
      if (searchLower.isEmpty) return true;
      final haystacks = <String>[
        player.name,
        player.teamName,
        player.teamShortName,
        player.position,
        player.positionDisplay,
        player.nationality,
        player.age.toString(),
      ];
      return haystacks.any((s) => s.toLowerCase().contains(searchLower));
    }

    return _availablePlayers.where((player) {
      final matchesSearch = matchesPlayerSearch(player);
      final matchesPosition =
          _positionFilter == 'All' || player.position == _positionFilter;
      final matchesTeam =
          _teamFilter == 'All Teams' || player.teamName == _teamFilter;

      // Smart Filtering: Auto-hide ineligible players
      bool matchesEligibility = true;
      if (!_showHiddenPlayers) {
        final isInTeam = inTeamPlayerIds.contains(player.id);

        if (!isInTeam) {
          if (fullTeams.contains(player.teamId) ||
              fullPositions.contains(player.position)) {
            matchesEligibility = false;
          }
        }
      }

      return matchesSearch &&
          matchesPosition &&
          matchesTeam &&
          matchesEligibility;
    }).toList();
  }

  Future<String?> _showTeamNamingDialog() {
    final TextEditingController _teamNameController = TextEditingController();
    _teamNameController.text = _teamController.teamName.value;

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
                // Get.snackbar(
                //   'Invalid Name',
                //   'Team name cannot be empty.',
                //   snackPosition: SnackPosition.BOTTOM,
                //   backgroundColor: Theme.of(context).colorScheme.error,
                //   colorText: Theme.of(context).colorScheme.onPrimary,
                // );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  List<Widget>? _buildSaveTeamButton() {
    return [
      Obx(() {
        // Only show save button if ENTIRE SQUAD (XI + Subs) is complete
        if (!_teamController.isSquadComplete) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
                blurRadius: 10,
                offset: Offset(
                  0,
                  -Responsive.responsiveSpacing(context) * 0.625,
                ),
              ),
            ],
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: ElevatedButton.icon(
                onPressed: () async {
                  // Double check squad completeness
                  if (!_teamController.isSquadComplete) {
                    Get.snackbar(
                      'Team Incomplete',
                      'Please complete your squad (11 Starters + 5 Substitutes) before saving.',
                      backgroundColor: Colors.orange,
                      colorText: Colors.white,
                    );
                    return;
                  }

                  // Show team naming dialog if team name is default
                  if (_teamController.teamName.value == 'My Team') {
                    final newTeamName = await _showTeamNamingDialog();
                    if (newTeamName == null) {
                      return; // User cancelled
                    }
                    _teamController.setTeamName(newTeamName);
                  }

                  try {
                    // Show loading indicator
                    Get.dialog(
                      const Center(child: CircularProgressIndicator()),
                      barrierDismissible: false,
                    );

                    // Save the general fantasy team

                    final success = await _teamController
                        .saveGeneralFantasyTeam();

                    // Close loading dialog
                    Get.back();

                    if (success) {
                      // Mark that team was just saved for processing state
                      try {
                        final teamManagementController =
                            Get.find<TeamManagementController>();
                        teamManagementController.markTeamJustSaved();
                      } catch (e) {
                        print('[DEBUG] Could not mark team as just saved: $e');
                      }

                      // Wait a moment for the snackbar to show, then navigate to main screen with My Team tab
                      await Future.delayed(const Duration(milliseconds: 300));
                      Get.offAllNamed(
                        AppRoutes.teamManagement,
                      ); // Navigate to MainScreen with My Team tab (mapping handled in router)
                    } else {
                      // Show error message
                      ToastService.showError(
                        'We encountered an issue saving your team. Please check your internet connection and try again.',
                      );
                    }
                  } catch (e) {
                    // Close loading dialog
                    Get.back();
                    ToastService.showError(
                      'We encountered an issue saving your team. Please check your internet connection and try again.',
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 24.0
                        : Responsive.isTablet(context)
                        ? 28.0
                        : 32.0,
                    vertical: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 14.0
                        : 16.0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                icon: Icon(
                  Icons.save,
                  size: Responsive.responsiveIconSize(context),
                ),
                label: Text(
                  'Save Team',
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 16,
                      tablet: 17,
                      desktop: 18,
                    ),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    ];
  }

  IconData _getPositionIconFromMainClass(String position) {
    switch (position) {
      case 'GK':
        return Icons.sports_soccer;
      case 'DEF':
        return Icons.security;
      case 'MID':
        return Icons.directions_run;
      case 'FWD':
        return Icons.sports_football;
      default:
        return Icons.help_outline;
    }
  }

  Widget _buildInstructionHeader() {
    return Container(
      margin: EdgeInsets.fromLTRB(
        Responsive.isMobile(context)
            ? 16
            : Responsive.isTablet(context)
            ? 24
            : 32,
        12,
        Responsive.isMobile(context)
            ? 16
            : Responsive.isTablet(context)
            ? 24
            : 32,
        8,
      ),
      padding: Responsive.responsiveHorizontalPadding(context).copyWith(
        top: Responsive.isMobile(context)
            ? 12
            : Responsive.isTablet(context)
            ? 14
            : 16,
        bottom: Responsive.isMobile(context)
            ? 12
            : Responsive.isTablet(context)
            ? 14
            : 16,
      ),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.primaryColor.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb_outline,
            color: AppTheme.primaryColor,
            size: Responsive.isMobile(context)
                ? 18
                : Responsive.isTablet(context)
                ? 20
                : 22,
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 12
                : Responsive.isTablet(context)
                ? 14
                : 16,
          ),
          Expanded(
            child: Text(
              'Assemble your ultimate fantasy squad from ${widget.selectedTeamName} players: Select a formation, draft top players, and lock in your starting XI.',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 13,
                  tablet: 14,
                  desktop: 15,
                ),
                color: Theme.of(
                  context,
                ).colorScheme.onSurface, // Uses black in light mode
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactStatusBar() {
    final bottomOffset = Responsive.isMobile(context)
        ? 16.0
        : Responsive.isTablet(context)
        ? 24.0
        : 32.0;
    final rightOffset = Responsive.isMobile(context)
        ? 16.0
        : Responsive.isTablet(context)
        ? 24.0
        : 32.0;
    final secondary = Theme.of(context).colorScheme.secondary;
    return Positioned(
      bottom: bottomOffset,
      right: rightOffset,
      child: Container(
        decoration: BoxDecoration(
          color: secondary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: secondary.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _showTeamSummaryDialog(),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.isMobile(context)
                    ? 20
                    : Responsive.isTablet(context)
                    ? 24
                    : 28,
                vertical: Responsive.isMobile(context)
                    ? 12
                    : Responsive.isTablet(context)
                    ? 14
                    : 16,
              ),
              child: Text(
                'Team Summary',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSecondary,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 17,
                    desktop: 18,
                  ),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'Build Your Team',
        actions: [
          IconButton(
            icon: const Icon(Icons.preview),
            onPressed: () => Get.to(() => const TeamPreviewScreen()),
            tooltip: 'View Team',
          ),
        ],
      ),
      body: Obx(() {
        // Only track loading state in the root Obx
        final isTeamLoading = _teamController.isTeamDataLoading.value;

        if (_isLoading || isTeamLoading) {
          return _buildShimmerLoading();
        }

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.maxContentWidth(context),
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    if (!_isConflictEditMode) _buildInstructionHeader(),
                    _buildSearchAndFilters(),
                    Expanded(child: _buildPlayersList()),
                  ],
                ),
                _buildCompactStatusBar(),
              ],
            ),
          ),
        );
      }),
      persistentFooterButtons: _buildSaveTeamButton(),
    );
  }

  Widget _buildShimmerLoading() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final highlightColor = isDark ? Colors.grey[700]! : Colors.grey[100]!;

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.maxContentWidth(context),
            ),
            child: Column(
              children: [
                // Instruction Header Shimmer
                Container(
                  height: 60,
                  margin: EdgeInsets.fromLTRB(
                    Responsive.isMobile(context) ? 16 : 32,
                    12,
                    Responsive.isMobile(context) ? 16 : 32,
                    8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),

                // Search and Filters Shimmer
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context) ? 16 : 32,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 100,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 100,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 110,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ],
                  ),
                ),

                // Player Cards Shimmer
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: Responsive.responsivePadding(context),
                  itemCount: 6,
                  itemBuilder: (context, index) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 120,
                                    height: 16,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 12,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        width: 60,
                                        height: 12,
                                        color: Colors.white,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 70,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    if (_isConflictEditMode) {
      final instruction = _buildOverflowInstruction(_positionOverflow);
      return Container(
        key: const ValueKey('conflict_edit_banner'),
        margin: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 16
              : Responsive.isTablet(context)
              ? 24
              : 32,
          vertical: 8,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.red.withOpacity(0.35), width: 1),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.red,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                instruction.isNotEmpty
                    ? instruction
                    : 'Fix position overflow to continue.',
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: _exitConflictEditMode,
              child: const Text(
                'Cancel Edit',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('search_and_filters'),
      margin: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16
            : Responsive.isTablet(context)
            ? 24
            : 32,
        vertical: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: _showSearch
                      ? AppTheme.primaryColor
                      : Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[700]
                      : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showSearch
                        ? AppTheme.primaryColor
                        : Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[600]!
                        : Colors.grey[300]!,
                    width: 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      _showSearch = !_showSearch;
                      if (!_showSearch) {
                        _searchController.clear();
                      }
                    });
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.isMobile(context)
                          ? 12
                          : Responsive.isTablet(context)
                          ? 14
                          : 16,
                      vertical: Responsive.isMobile(context)
                          ? 8
                          : Responsive.isTablet(context)
                          ? 10
                          : 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search,
                          color: _showSearch
                              ? Colors.white
                              : Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[400]
                              : Colors.grey[600],
                          size: Responsive.isMobile(context)
                              ? 18
                              : Responsive.isTablet(context)
                              ? 20
                              : 22,
                        ),
                        SizedBox(
                          width: Responsive.isMobile(context)
                              ? 6
                              : Responsive.isTablet(context)
                              ? 8
                              : 10,
                        ),
                        Text(
                          'Search',
                          style: TextStyle(
                            color: _showSearch
                                ? Colors.white
                                : Theme.of(context).brightness ==
                                      Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8
                    : Responsive.isTablet(context)
                    ? 10
                    : 12,
              ),

              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8
                    : Responsive.isTablet(context)
                    ? 10
                    : 12,
              ),
              Container(
                decoration: BoxDecoration(
                  color: _showFilters
                      ? AppTheme.accentColor
                      : Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[700]
                      : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showFilters
                        ? AppTheme.accentColor
                        : Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[600]!
                        : Colors.grey[300]!,
                    width: 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      _showFilters = !_showFilters;
                    });
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.isMobile(context)
                          ? 12
                          : Responsive.isTablet(context)
                          ? 14
                          : 16,
                      vertical: Responsive.isMobile(context)
                          ? 8
                          : Responsive.isTablet(context)
                          ? 10
                          : 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list,
                          color: _showFilters
                              ? Colors.white
                              : Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[400]
                              : Colors.grey[600],
                          size: Responsive.isMobile(context)
                              ? 18
                              : Responsive.isTablet(context)
                              ? 20
                              : 22,
                        ),
                        SizedBox(
                          width: Responsive.isMobile(context)
                              ? 6
                              : Responsive.isTablet(context)
                              ? 8
                              : 10,
                        ),
                        Text(
                          'Filter',
                          style: TextStyle(
                            color: _showFilters
                                ? Colors.white
                                : Theme.of(context).brightness ==
                                      Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Formation: single action opens dialog directly (no one-item popup menu)
              Tooltip(
                message: 'Formation',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _showFormationDialog,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]
                            : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[600]!
                              : Colors.grey[300]!,
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            'lib/assets/svgs/formation.svg',
                            width: 18,
                            height: 18,
                            colorFilter: ColorFilter.mode(
                              Theme.of(context).brightness == Brightness.dark
                                  ? Colors.grey[400]!
                                  : Colors.grey[600]!,
                              BlendMode.srcIn,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Formation',
                            style: TextStyle(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (_positionFilter != 'All')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 12,
                        color: AppTheme.primaryColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_positionFilter != 'All' ? 1 : 0} Active',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_showSearch) ...[
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12
                  : Responsive.isTablet(context)
                  ? 14
                  : 16,
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.shadow.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search players by name, team, or position...',
                  hintStyle: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[400]
                        : Colors.grey[500],
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 13,
                      tablet: 14,
                      desktop: 15,
                    ),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppTheme.primaryColor,
                    size: Responsive.isMobile(context)
                        ? 18
                        : Responsive.isTablet(context)
                        ? 20
                        : 22,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[500],
                            size: Responsive.isMobile(context)
                                ? 16
                                : Responsive.isTablet(context)
                                ? 18
                                : 20,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          tooltip: 'Clear search',
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 12
                        : Responsive.isTablet(context)
                        ? 16
                        : 20,
                    vertical: Responsive.isMobile(context)
                        ? 10
                        : Responsive.isTablet(context)
                        ? 12
                        : 14,
                  ),
                ),
                style: TextStyle(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 13,
                    tablet: 14,
                    desktop: 15,
                  ),
                ),
              ),
            ),
          ],
          if (_showFilters) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[600]!
                      : Colors.grey[300]!,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.shadow.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.filter_list,
                        color: AppTheme.primaryColor,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Filter Options',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _positionFilter = 'All';
                            _teamFilter = 'All Teams';
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                        ),
                        child: Text(
                          'Clear All',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.accentColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  // const SizedBox(height: 2), // Reduced from 16
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Team',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.grey[600]!
                                      : Colors.grey[300]!,
                                  width: 1,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _teamNames.contains(_teamFilter)
                                      ? _teamFilter
                                      : 'All Teams',
                                  isExpanded:
                                      true, // Make dropdown fill the container
                                  isDense: true,
                                  icon: const Icon(Icons.arrow_drop_down),
                                  borderRadius: BorderRadius.circular(12),
                                  dropdownColor: Theme.of(
                                    context,
                                  ).colorScheme.surface,
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  items: _teamNames
                                      .map<DropdownMenuItem<String>>((
                                        String value,
                                      ) {
                                        return DropdownMenuItem<String>(
                                          value: value,
                                          child: Text(
                                            value,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: value == 'All Teams'
                                                  ? (Theme.of(
                                                              context,
                                                            ).brightness ==
                                                            Brightness.dark
                                                        ? Colors.grey[400]
                                                        : Colors.grey[600])
                                                  : Theme.of(
                                                      context,
                                                    ).colorScheme.onSurface,
                                              fontWeight: value == 'All Teams'
                                                  ? FontWeight.w500
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      })
                                      .toList(),
                                  onChanged: (String? newValue) {
                                    if (newValue != null) {
                                      setState(() {
                                        _teamFilter = newValue;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 12), // Spacing between columns
                      // POSITION FILTER COLUMN
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Position',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.grey[600]!
                                      : Colors.grey[300]!,
                                  width: 1,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _positionFilter,
                                  isExpanded:
                                      true, // Make dropdown fill the container
                                  isDense: true,
                                  icon: const Icon(Icons.arrow_drop_down),
                                  borderRadius: BorderRadius.circular(12),
                                  dropdownColor: Theme.of(
                                    context,
                                  ).colorScheme.surface,
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  items: ['All', 'GK', 'DEF', 'MID', 'FWD'].map(
                                    (pos) {
                                      return DropdownMenuItem(
                                        value: pos,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (pos != 'All') ...[
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: _getPositionColor(pos),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Text(
                                              pos == 'All'
                                                  ? 'All Positions'
                                                  : pos,
                                              style: TextStyle(
                                                color: pos == 'All'
                                                    ? (Theme.of(
                                                                context,
                                                              ).brightness ==
                                                              Brightness.dark
                                                          ? Colors.grey[400]
                                                          : Colors.grey[600])
                                                    : _getPositionColor(pos),
                                                fontWeight: pos == 'All'
                                                    ? FontWeight.w500
                                                    : FontWeight.w600,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _positionFilter = value!;
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Auto-Hide Toggle
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[800]
                          : Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SwitchListTile(
                      title: Text(
                        'Show Hidden Players',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'Include ineligible players (limit reached)',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                      value: _showHiddenPlayers,
                      onChanged: (bool value) {
                        setState(() {
                          _showHiddenPlayers = value;
                        });
                      },
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
                      activeColor: AppTheme.primaryColor,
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

  Widget _buildPlayersList() {
    if (_filteredPlayers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: Responsive.isMobile(context)
                  ? 64
                  : Responsive.isTablet(context)
                  ? 72
                  : 80,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey[500]
                  : Colors.grey[400],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16
                  : Responsive.isTablet(context)
                  ? 20
                  : 24,
            ),
            Text(
              _showHiddenPlayers
                  ? 'No players found'
                  : 'No eligible players found',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[500],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (!_showHiddenPlayers)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32.0),
                child: Text(
                  'Try enabling "Show Hidden Players" to see players who have reached their limits.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ),

            SizedBox(
              height: Responsive.isMobile(context)
                  ? 8
                  : Responsive.isTablet(context)
                  ? 10
                  : 12,
            ),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    // if (Responsive.isDesktop(context)) {
    //   // Use grid layout for desktop
    //   return FadeTransition(
    //     opacity: _fadeAnimation,
    //     child: GridView.builder(
    //       padding: Responsive.responsivePadding(context),
    //       gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
    //         crossAxisCount: 2,
    //         crossAxisSpacing: Responsive.isMobile(context) ? 16 : Responsive.isTablet(context) ? 20 : 24,
    //         mainAxisSpacing: Responsive.isMobile(context) ? 16 : Responsive.isTablet(context) ? 20 : 24,
    //         childAspectRatio: 2.4,
    //       ),
    //       itemCount: _filteredPlayers.length,
    //       itemBuilder: (context, index) {
    //         final player = _filteredPlayers[index];
    //         return _PlayerCard(player: player);
    //       },
    //     ),
    //   );
    // }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ListView.builder(
        padding: Responsive.responsivePadding(context),
        itemCount: _filteredPlayers.length,
        itemBuilder: (context, index) {
          final player = _filteredPlayers[index];
          return _PlayerCard(
            player: player,
            onPlayerRemoved: _onConflictPlayerRemoved,
          );
        },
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

  // Show team summary dialog (Refactored)
  void _showTeamSummaryDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.dashboard,
              color: AppTheme.primaryColor,
              size: Responsive.responsiveIconSize(context),
            ),
            SizedBox(width: Responsive.responsiveSpacing(context)),
            Text(
              'Team Summary',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 20,
                  tablet: 22,
                  desktop: 24,
                ),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: Responsive.maxContentWidth(context),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Overall Team Progress
                Container(
                  padding: Responsive.responsivePadding(context),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withOpacity(0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Squad Completeness',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Obx(
                        () => Text(
                          '${_teamController.totalTeamSize}/16',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _teamController.isSquadComplete
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Formation & Position Status
                Obx(() {
                  final formationName =
                      _teamController.selectedFormation.value?.name ?? '4-4-2';
                  return Container(
                    padding: Responsive.responsivePadding(context),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.sports_soccer,
                              size: 20,
                              color: AppTheme.primaryColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Formation: $formationName',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Position Status (Total Squad)',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildPositionStatus(
                              'GK',
                              ScoringSystem.maxGK,
                              Colors.orange,
                            ),
                            _buildPositionStatus(
                              'DEF',
                              ScoringSystem.maxDEF,
                              Colors.blue,
                            ),
                            _buildPositionStatus(
                              'MID',
                              ScoringSystem.maxMID,
                              Colors.green,
                            ),
                            _buildPositionStatus(
                              'FWD',
                              ScoringSystem.maxFWD,
                              Colors.red,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // 3. Starting XI Section
                _buildPlayerListSection(
                  title: 'Starting XI',
                  players: _teamController.selected,
                  maxCount: 11,
                  color: Colors.blue,
                ),

                const SizedBox(height: 16),

                // 4. Substitutes Section
                _buildPlayerListSection(
                  title: 'Substitutes',
                  players: _teamController.substitutes,
                  maxCount: 5,
                  color: Colors.purple,
                ),

                const SizedBox(height: 24),

                // 5. Preview Team Button
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context); // Close dialog first
                    Get.toNamed(AppRoutes.teamPreview);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.preview),
                  label: const Text('Preview Team'),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionStatus(String pos, int max, Color color) {
    // Helper to obtain position count safely
    int getCount(String p) {
      if (p == 'GK')
        return _teamController.selected
                .where((player) => player.position == 'GK')
                .length +
            _teamController.substitutes
                .where((player) => player.position == 'GK')
                .length;
      if (p == 'DEF')
        return _teamController.selected
                .where((player) => player.position == 'DEF')
                .length +
            _teamController.substitutes
                .where((player) => player.position == 'DEF')
                .length;
      if (p == 'MID')
        return _teamController.selected
                .where((player) => player.position == 'MID')
                .length +
            _teamController.substitutes
                .where((player) => player.position == 'MID')
                .length;
      if (p == 'FWD')
        return _teamController.selected
                .where((player) => player.position == 'FWD')
                .length +
            _teamController.substitutes
                .where((player) => player.position == 'FWD')
                .length;
      return 0;
    }

    final count = getCount(pos);
    final isFull = count >= max;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Text(
            pos,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$count/$max',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isFull
                ? Colors.green
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  // Helper widget for player lists
  Widget _buildPlayerListSection({
    required String title,
    required List<PremierLeaguePlayer> players,
    required int maxCount,
    required Color color,
  }) {
    return Obx(() {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: color.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(12),
          color: color.withOpacity(0.05),
        ),
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$title',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                  Text(
                    '(${players.length}/$maxCount)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: players.length == maxCount
                          ? Colors.green
                          : (players.length > maxCount ? Colors.orange : color),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // List
            if (players.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'No players selected',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: players.length,
                itemBuilder: (context, index) {
                  final p = players[index];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Colors.grey.withOpacity(0.1)),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Position Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getPositionColor(
                              p.position,
                            ).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            p.position,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _getPositionColor(p.position),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          p.teamShortName,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      );
    });
  }
  // Coach selection removed - manager is now assigned automatically

  Widget responsiveDialogContent(BuildContext context, Widget child) {
    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.isDesktop(context)
              ? Responsive.maxContentWidth(context)
              : double.infinity,
        ),
        child: child,
      ),
    );
  }

  // Show formation selection dialog with proper object matching
  void _showFormationDialog({Formation? initialFormation}) {
    // Find the matching formation object from _formations list to avoid dropdown crash
    Formation? tempSelectedFormation;
    try {
      tempSelectedFormation = _formations.firstWhere(
        (f) => f.name == (initialFormation?.name ?? _selectedFormation?.name),
      );
    } catch (e) {
      tempSelectedFormation = _formations.isNotEmpty ? _formations.first : null;
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.sports_soccer, color: AppTheme.accentColor),
                const SizedBox(width: 8),
                Text(
                  'Select Formation',
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            content: responsiveDialogContent(
              context,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Formation>(
                    value: tempSelectedFormation,
                    decoration: InputDecoration(
                      labelText: 'Formation',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: _formations.map((formation) {
                      return DropdownMenuItem(
                        value: formation,
                        child: Text(
                          formation.name,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setDialogState(() {
                        tempSelectedFormation = value;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  if (tempSelectedFormation != null) ...[
                    Text(
                      'Position Requirements:',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...tempSelectedFormation!.positions.entries.map((entry) {
                      final currentCount = _teamController.selected
                          .where((p) => p.position == entry.key)
                          .length;
                      final requiredCount = entry.value;
                      final overflowCount = currentCount - requiredCount;
                      final isOverflow = overflowCount > 0;
                      final isExact = currentCount == requiredCount;
                      final rowColor = isOverflow
                          ? Colors.red
                          : (isExact ? Colors.green : Colors.grey[600]);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              _getPositionIconFromMainClass(entry.key),
                              color: isOverflow
                                  ? Colors.red
                                  : (isExact
                                      ? Colors.green
                                      : Colors.orange[800]),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${entry.key}: $currentCount/$requiredCount',
                                style: GoogleFonts.poppins(
                                  color: rowColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (isOverflow)
                              Icon(
                                Icons.error_rounded,
                                color: Colors.red[700],
                                size: 18,
                              )
                            else if (isExact)
                              Icon(
                                Icons.check_circle_rounded,
                                color: Colors.green,
                                size: 18,
                              )
                            else
                              Icon(
                                Icons.hourglass_top_rounded,
                                color: Colors.orange[700],
                                size: 18,
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (() {
                                final formation = tempSelectedFormation!;
                                int totalRequired = 0;
                                int totalFilled = 0;
                                for (final entry
                                    in formation.positions.entries) {
                                  final currentCount = _teamController.selected
                                      .where((p) => p.position == entry.key)
                                      .length;
                                  totalRequired += entry.value;
                                  totalFilled += currentCount.clamp(
                                    0,
                                    entry.value,
                                  );
                                }
                                if (totalRequired == 0) return 0.0;
                                return totalFilled / totalRequired;
                              })(),
                              backgroundColor: Colors.grey[300],
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppTheme.primaryColor,
                              ),
                              minHeight: 6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${(() {
                            final formation = tempSelectedFormation!;
                            int totalRequired = 0;
                            int totalFilled = 0;
                            for (final entry in formation.positions.entries) {
                              final currentCount = _teamController.selected.where((p) => p.position == entry.key).length;
                              totalRequired += entry.value;
                              totalFilled += currentCount.clamp(0, entry.value);
                            }
                            final value = totalRequired > 0 ? (totalFilled / totalRequired) : 0.0;
                            return (value * 100).toStringAsFixed(0);
                          })()}%',
                          style: GoogleFonts.poppins(
                            color: AppTheme.primaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Builder(
                      builder: (_) {
                        final formation = tempSelectedFormation;
                        if (formation == null) return const SizedBox.shrink();
                        final overflow = _computePositionOverflow(formation);
                        if (overflow.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: Colors.red.shade800,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _buildOverflowInstruction(overflow),
                                    style: GoogleFonts.poppins(
                                      color: Colors.red.shade900,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _pendingFormation = null;
                    _positionOverflow = <String, int>{};
                    _isConflictEditMode = false;
                  });
                  Navigator.of(context).pop();
                },
                child: Text(
                  'Cancel',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (tempSelectedFormation == null) return;
                  final overflow = _computePositionOverflow(
                    tempSelectedFormation!,
                  );

                  if (overflow.isNotEmpty) {
                    Navigator.of(context).pop();
                    _startConflictEditMode(tempSelectedFormation!, overflow);
                    return;
                  }

                  setState(() {
                    _selectedFormation = tempSelectedFormation;
                    _pendingFormation = null;
                    _positionOverflow = <String, int>{};
                    _isConflictEditMode = false;
                    _teamController.selectFormation(tempSelectedFormation!);
                  });
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      tempSelectedFormation != null &&
                          _computePositionOverflow(
                            tempSelectedFormation!,
                          ).isNotEmpty
                      ? Colors.red
                      : AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  tempSelectedFormation != null &&
                          _computePositionOverflow(
                            tempSelectedFormation!,
                          ).isNotEmpty
                      ? 'Edit'
                      : 'Apply',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final PremierLeaguePlayer player;
  final Future<void> Function()? onPlayerRemoved;

  const _PlayerCard({required this.player, this.onPlayerRemoved});

  Color _getPositionColorFromPlayerCard(String position) {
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

  bool _isPositionFull(
    String position,
    TeamController teamController,
    Formation? selectedFormation,
  ) {
    int requiredCount;
    if (selectedFormation != null) {
      requiredCount = selectedFormation.positions[position] ?? 0;
    } else {
      // Fallback to squad limits if no formation selected
      // Note: This shows progress against TOTAL squad limit (Starters + Subs)
      switch (position) {
        case 'GK':
          requiredCount = ScoringSystem.maxGK;
          break;
        case 'DEF':
          requiredCount = ScoringSystem.maxDEF;
          break;
        case 'MID':
          requiredCount = ScoringSystem.maxMID;
          break;
        case 'FWD':
          requiredCount = ScoringSystem.maxFWD;
          break;
        default:
          requiredCount = 0;
      }
    }

    final currentCount = teamController.getPositionCount(
      position,
    ); // Check total squad count
    return currentCount >= requiredCount;
  }

  String _getPositionStatus(
    String position,
    TeamController teamController,
    Formation? selectedFormation,
  ) {
    int requiredCount;
    int currentCount;

    if (selectedFormation != null) {
      // Show progress against Formation (Starting XI only)
      requiredCount = selectedFormation.positions[position] ?? 0;
      currentCount = teamController.selected
          .where((p) => p.position == position)
          .length;
    } else {
      // Show progress against Squad Limits (Total)
      switch (position) {
        case 'GK':
          requiredCount = ScoringSystem.maxGK;
          break;
        case 'DEF':
          requiredCount = ScoringSystem.maxDEF;
          break;
        case 'MID':
          requiredCount = ScoringSystem.maxMID;
          break;
        case 'FWD':
          requiredCount = ScoringSystem.maxFWD;
          break;
        default:
          requiredCount = 0;
      }
      currentCount = teamController.getPositionCount(position);
    }

    if (currentCount >= requiredCount) {
      return 'Position Full';
    }
    return '${currentCount}/${requiredCount}';
  }

  bool _canAddPlayer(
    PremierLeaguePlayer player,
    TeamController teamController,
    Formation? selectedFormation,
    bool isInTeam,
  ) {
    if (isInTeam) return true; // Can always remove if already in team

    // Check Max 3 Players per Premier League Team
    if (teamController.getPlayerCountFromTeam(player.teamId) >= 3) {
      return false;
    }

    // Check if we already have 11 players in starting XI
    if (teamController.selected.length >= 11) {
      return false;
    }

    if (selectedFormation == null)
      return true; // Can add if no formation selected

    final requiredCount = selectedFormation.positions[player.position] ?? 0;
    final currentCount = teamController.selected
        .where((p) => p.position == player.position)
        .length;

    return currentCount < requiredCount;
  }

  String _getDisabledReason(
    PremierLeaguePlayer player,
    TeamController teamController,
    Formation? selectedFormation,
    bool isInTeam,
  ) {
    if (isInTeam) return '';

    if (teamController.getPlayerCountFromTeam(player.teamId) >= 3) {
      return 'Max 3 players from ${player.teamName}';
    }

    if (teamController.selected.length >= 11) {
      return 'Starting XI is full';
    }

    if (selectedFormation != null) {
      final requiredCount = selectedFormation.positions[player.position] ?? 0;
      final currentCount = teamController.selected
          .where((p) => p.position == player.position)
          .length;
      if (currentCount >= requiredCount) {
        return 'Position ${player.position} is full';
      }
    }

    return '';
  }

  bool _canAddSubstitute(
    PremierLeaguePlayer player,
    TeamController teamController,
    bool isInTeam,
  ) {
    if (isInTeam || teamController.isInSubstitutes(player.id)) return false;

    // Check Max 3 Players per Premier League Team
    if (teamController.getPlayerCountFromTeam(player.teamId) >= 3) {
      return false;
    }

    // Check if substitutes are full
    if (teamController.isSubstitutesFull) {
      return false;
    }

    // Check Total Position Limits (Squad)
    if (teamController.isPositionFull(player.position)) {
      return false;
    }

    return true;
  }

  String _getSubDisabledReason(
    PremierLeaguePlayer player,
    TeamController teamController,
    Formation? selectedFormation,
  ) {
    if (teamController.getPlayerCountFromTeam(player.teamId) >= 3) {
      return 'Max 3 players from ${player.teamName}';
    }

    if (teamController.isSubstitutesFull) {
      return 'Substitutes are full';
    }

    if (teamController.isPositionFull(player.position)) {
      return 'Squad limit for ${player.position} reached';
    }

    return '';
  }

  @override
  Widget build(BuildContext context) {
    final teamController = Get.find<TeamController>();

    return Obx(() {
      final isInTeam = teamController.isInTeam(player.id);
      final selectedFormation = teamController.selectedFormation.value;
      final isPositionFull = _isPositionFull(
        player.position,
        teamController,
        selectedFormation,
      );
      final positionStatus = _getPositionStatus(
        player.position,
        teamController,
        selectedFormation,
      );
      final canAdd = _canAddPlayer(
        player,
        teamController,
        selectedFormation,
        isInTeam,
      );
      final canAddSub = _canAddSubstitute(player, teamController, isInTeam);

      final avatarSize = Responsive.isMobile(context)
          ? 50.0
          : Responsive.isTablet(context)
          ? 56.0
          : 60.0;
      return Card(
        margin: EdgeInsets.only(
          bottom: Responsive.isMobile(context)
              ? 12
              : Responsive.isTablet(context)
              ? 16
              : 20,
        ),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: EdgeInsets.all(
            Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),
          child: Row(
            children: [
              // Player photo
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: AppTheme.primaryColor.withOpacity(0.3),
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: player.fullPhotoUrl.isNotEmpty
                      ? Image.network(
                          player.fullPhotoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[700]
                                  : Colors.grey[200],
                              child: Icon(
                                Icons.person,
                                size: avatarSize * 0.56,
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            );
                          },
                        )
                      : Container(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[700]
                              : Colors.grey[200],
                          child: Icon(
                            Icons.person,
                            size: avatarSize * 0.56,
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                        ),
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8
                    : Responsive.isTablet(context)
                    ? 10
                    : 12,
              ),

              // Player info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 3
                          : Responsive.isTablet(context)
                          ? 4
                          : 5,
                    ),

                    // Position and team row
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _getPositionColorFromPlayerCard(
                              player.position,
                            ).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            player.position,
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 11,
                                tablet: 12,
                                desktop: 13,
                              ),
                              fontWeight: FontWeight.bold,
                              color: _getPositionColorFromPlayerCard(
                                player.position,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: Responsive.isMobile(context)
                              ? 6
                              : Responsive.isTablet(context)
                              ? 8
                              : 10,
                        ),
                        Flexible(
                          child: Text(
                            player.teamShortName,
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 11,
                                tablet: 12,
                                desktop: 13,
                              ),
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 6
                          : Responsive.isTablet(context)
                          ? 8
                          : 10,
                    ),

                    // Age and cost row
                    Row(
                      children: [
                        Text(
                          'Age: ${player.age}',
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 11,
                              tablet: 12,
                              desktop: 13,
                            ),
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    if (true) ...[
                      // Always show position status chip
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 3
                            : Responsive.isTablet(context)
                            ? 4
                            : 5,
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 5
                              : Responsive.isTablet(context)
                              ? 6
                              : 8,
                          vertical: Responsive.isMobile(context)
                              ? 2
                              : Responsive.isTablet(context)
                              ? 3
                              : 4,
                        ),
                        decoration: BoxDecoration(
                          color: isPositionFull
                              ? Colors.red.withOpacity(0.1)
                              : Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isPositionFull
                                ? Colors.red.withOpacity(0.3)
                                : Colors.green.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          positionStatus,
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 9,
                              tablet: 10,
                              desktop: 11,
                            ),
                            fontWeight: FontWeight.w600,
                            color: isPositionFull ? Colors.red : Colors.green,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 8
                    : Responsive.isTablet(context)
                    ? 10
                    : 12,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Button
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 70
                        : Responsive.isTablet(context)
                        ? 80
                        : 90,
                    height: Responsive.isMobile(context)
                        ? 32
                        : Responsive.isTablet(context)
                        ? 36
                        : 40,
                    child: Tooltip(
                      message: !canAdd && !isInTeam
                          ? _getDisabledReason(
                              player,
                              teamController,
                              selectedFormation,
                              isInTeam,
                            )
                          : '',
                      child: Obx(() {
                        final isLoading =
                            teamController.isPlayerOperationLoading.value;
                        final isEnabled = canAdd && !isLoading;
                        return ElevatedButton(
                          onPressed: isEnabled
                              ? () async {
                                  if (isInTeam) {
                                    await teamController.removePlayer(
                                      player.id,
                                    );
                                    if (onPlayerRemoved != null) {
                                      await onPlayerRemoved!();
                                    }
                                  } else {
                                    await teamController.addPlayer(player);
                                  }
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isInTeam
                                ? Colors.red
                                : (canAdd ? AppTheme.accentColor : Colors.grey),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.withOpacity(
                              0.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: Responsive.isMobile(context)
                                  ? 8
                                  : Responsive.isTablet(context)
                                  ? 10
                                  : 12,
                              vertical: Responsive.isMobile(context)
                                  ? 6
                                  : Responsive.isTablet(context)
                                  ? 8
                                  : 10,
                            ),
                          ),
                          child: Text(
                            isInTeam ? 'Remove' : 'Add',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 11,
                                tablet: 12,
                                desktop: 13,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  if (!isInTeam &&
                      !teamController.isInSubstitutes(player.id)) ...[
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 4
                          : Responsive.isTablet(context)
                          ? 6
                          : 8,
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 70
                          : Responsive.isTablet(context)
                          ? 80
                          : 90,
                      height: Responsive.isMobile(context)
                          ? 24
                          : Responsive.isTablet(context)
                          ? 28
                          : 32,
                      child: Tooltip(
                        message: !canAddSub
                            ? _getSubDisabledReason(
                                player,
                                teamController,
                                selectedFormation,
                              )
                            : '',
                        child: ElevatedButton(
                          onPressed: canAddSub
                              ? () => teamController.addSubstitute(player)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: !canAddSub
                                ? Colors.grey
                                : const Color.fromARGB(255, 103, 167, 40),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.withOpacity(
                              0.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: Responsive.isMobile(context)
                                  ? 6
                                  : Responsive.isTablet(context)
                                  ? 8
                                  : 10,
                              vertical: Responsive.isMobile(context)
                                  ? 4
                                  : Responsive.isTablet(context)
                                  ? 5
                                  : 6,
                            ),
                          ),
                          child: Text(
                            'Sub',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 10,
                                tablet: 11,
                                desktop: 12,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (teamController.isInSubstitutes(player.id)) ...[
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 4
                          : Responsive.isTablet(context)
                          ? 6
                          : 8,
                    ),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 70
                          : Responsive.isTablet(context)
                          ? 80
                          : 90,
                      height: Responsive.isMobile(context)
                          ? 24
                          : Responsive.isTablet(context)
                          ? 28
                          : 32,
                      child: ElevatedButton(
                        onPressed: () =>
                            teamController.removeSubstitute(player.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.error,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: Responsive.isMobile(context)
                                ? 6
                                : Responsive.isTablet(context)
                                ? 8
                                : 10,
                            vertical: Responsive.isMobile(context)
                                ? 4
                                : Responsive.isTablet(context)
                                ? 5
                                : 6,
                          ),
                        ),
                        child: Text(
                          'Remove',
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 9,
                              tablet: 10,
                              desktop: 11,
                            ),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
