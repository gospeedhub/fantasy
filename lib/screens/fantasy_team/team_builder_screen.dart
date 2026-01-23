import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import '../../models/formation_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/coach_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/team_management_controller.dart';
import '../../controllers/home_controller.dart';
import '../../services/activity_tracking_service.dart';
import 'team_preview_screen.dart';
import '../../widgets/main_app_bar.dart';

class TeamBuilderScreen extends StatefulWidget {
  final String? leagueId;
  final String? selectedTeamId;
  final String? selectedTeamName;
  final int? bottomNavIndex;

  const TeamBuilderScreen({
    super.key,
    this.leagueId,
    this.selectedTeamId,
    this.selectedTeamName,
    this.bottomNavIndex,
  });

  @override
  State<TeamBuilderScreen> createState() => _TeamBuilderScreenState();
}

class _TeamBuilderScreenState extends State<TeamBuilderScreen>
    with TickerProviderStateMixin {
  final EnhancedPremierLeagueService _service = EnhancedPremierLeagueService();
  final TeamController _teamController = Get.find<TeamController>();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  List<Formation> _formations = [];
  Formation? _selectedFormation;
  List<Coach> _coaches = [];
  Coach? _selectedCoach;
  List<PremierLeaguePlayer> _availablePlayers = [];
  bool _isLoading = true;
  String _positionFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  bool _showSearch = false;
  bool _showFilters = false;
  Map<String, dynamic> _dataSourceInfo = {};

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
          _teamController.selectedCoach.value != null ||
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

      // Get data source info
      _dataSourceInfo = ApiFootballConfigService.getConfigInfo();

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

      final formations = await _service.getFormations();
      List<PremierLeaguePlayer> players;
      List<Coach> coaches;

      if (widget.selectedTeamId != null) {
        players = await _service.getTeamPlayers(widget.selectedTeamId!);
        coaches = await _service.getCoaches();
        coaches = coaches
            .where((coach) => coach.teamId == widget.selectedTeamId)
            .toList();

        if (coaches.isEmpty) {
          coaches = await _service.getCoaches();
          debugPrint(
            '[WARNING] No coach found for team ${widget.selectedTeamId}, showing all coaches',
          );
        }
      } else {
        players = await _service.getAllPlayers();
        coaches = await _service.getCoaches();
      }

      setState(() {
        _formations = formations;
        _coaches = coaches;
        _availablePlayers = players;
        _isLoading = false;
      });

      // Show data source info
      final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      // Get.snackbar(
      //   'Team Builder Loaded',
      //   'Loaded ${players.length} players from $dataSource',
      //   backgroundColor: Colors.green,
      //   colorText: Theme.of(context).colorScheme.onPrimary,
      //   duration: const Duration(seconds: 2),
      // );

      if (hasDraftToRestore) {
        // Find matching formation object from formations list to ensure consistency
        final controllerFormation = _teamController.selectedFormation.value;
        try {
          _selectedFormation = formations.firstWhere(
            (f) => f.name == controllerFormation?.name,
          );
        } catch (e) {
          _selectedFormation = formations.isNotEmpty ? formations.first : null;
        }
        _selectedCoach = _teamController.selectedCoach.value;
        debugPrint('[SUCCESS] TeamBuilderScreen: Restored draft team state');
      } else {
        _selectedFormation = formations.isNotEmpty ? formations.first : null;
        _selectedCoach = coaches.isNotEmpty ? coaches.first : null;

        if (widget.selectedTeamName != null) {
          _teamController.teamName.value = widget.selectedTeamName!;
        }
        if (_selectedFormation != null) {
          _teamController.selectFormation(_selectedFormation!);
        }
        if (_selectedCoach != null) {
          _teamController.selectCoach(_selectedCoach!);
        }
        if (widget.selectedTeamId != null) {
          _teamController.setSelectedTeam(widget.selectedTeamId!);
        }
      }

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

  List<PremierLeaguePlayer> get _filteredPlayers {
    return _availablePlayers.where((player) {
      final matchesSearch = player.name.toLowerCase().contains(
        _searchController.text.toLowerCase(),
      );
      final matchesPosition =
          _positionFilter == 'All' || player.position == _positionFilter;
      return matchesSearch && matchesPosition;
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
        // Only show save button if team formation is complete
        if (!_teamController.isFormationComplete) {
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
                  // Check if team formation is complete before proceeding
                  if (!_teamController.isFormationComplete) {
                    // Get.snackbar(
                    //   'Incomplete Team',
                    //   'Please complete your team formation (11 players required) before saving.',
                    //   backgroundColor: Theme.of(context).colorScheme.error,
                    //   colorText: Theme.of(context).colorScheme.onPrimary,
                    //   duration: const Duration(milliseconds: 1500),
                    // );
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

                      // Show success message
                      // Get.snackbar(
                      //   'Success',
                      //   'Team "${_teamController.teamName.value}" saved successfully!',
                      //   backgroundColor: Colors.green,
                      //   colorText: Colors.white,
                      //   duration: const Duration(milliseconds: 1500),
                      // );

                      // Wait a moment for the snackbar to show, then navigate to main screen with My Team tab
                      await Future.delayed(const Duration(milliseconds: 300));
                      Get.offAllNamed(
                        '/main',
                        arguments: {'initialIndex': 1},
                      ); // Navigate to MainScreen with My Team tab
                    } else {
                      // Show error message
                      // Get.snackbar(
                      //   'Error',
                      //   'Failed to save team. Please try again.',
                      //   backgroundColor: Theme.of(context).colorScheme.error,
                      //   colorText: Colors.white,
                      //   duration: const Duration(milliseconds: 1500),
                      // );
                    }
                  } catch (e) {
                    // Close loading dialog
                    Get.back();

                    // Get.snackbar(
                    //   'Error',
                    //   'Failed to save team: $e',
                    //   backgroundColor: Theme.of(context).colorScheme.error,
                    //   colorText: Theme.of(context).colorScheme.onPrimary,
                    //   duration: const Duration(milliseconds: 1500),
                    // );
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
        color: AppTheme.primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.1),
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
              'Build your fantasy team: Choose formation, draft players, and preview your squad',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 13,
                  tablet: 14,
                  desktop: 15,
                ),
                color: Colors.grey[700],
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamIntegrityWarning() {
    if (widget.selectedTeamId == null) return const SizedBox.shrink();

    return Container(
      margin: EdgeInsets.fromLTRB(
        Responsive.isMobile(context)
            ? 16
            : Responsive.isTablet(context)
            ? 24
            : 32,
        0,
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
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_outlined,
            color: Colors.orange[700],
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
              'You can only select players from ${widget.selectedTeamName}. Players from other teams will be blocked.',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 13,
                  tablet: 14,
                  desktop: 15,
                ),
                color: Colors.orange[700],
                height: 1.3,
                fontWeight: FontWeight.w500,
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
    return Positioned(
      bottom: bottomOffset,
      right: rightOffset,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primaryColor, AppTheme.accentColor],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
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
                  color: Colors.white,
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.maxContentWidth(context),
                ),
                child: Stack(
                  children: [
                    Column(
                      children: [
                        _buildInstructionHeader(),
                        _buildTeamIntegrityWarning(),
                        _buildSearchAndFilters(),
                        Expanded(child: _buildPlayersList()),
                      ],
                    ),
                    _buildCompactStatusBar(),
                  ],
                ),
              ),
            ),
      persistentFooterButtons: _buildSaveTeamButton(),
    );
  }

  Widget _buildSearchAndFilters() {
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
              // Formation Settings Button
              PopupMenuButton<String>(
                tooltip: 'Formation Settings',
                onSelected: (value) {
                  if (value == 'formation') {
                    _showFormationDialog();
                  } else if (value == 'coach') {
                    _showCoachDialog();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'formation',
                    child: Row(
                      children: [
                        SvgPicture.asset(
                          'lib/assets/svgs/formation.svg',
                          width: 18,
                          height: 18,
                          colorFilter: ColorFilter.mode(
                            AppTheme.primaryColor,
                            BlendMode.srcIn,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('Formation'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'coach',
                    child: Row(
                      children: [
                        Icon(Icons.person, color: Colors.orange),
                        const SizedBox(width: 8),
                        const Text('Coach'),
                      ],
                    ),
                  ),
                ],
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
                          color: Theme.of(context).brightness == Brightness.dark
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
              const Spacer(),
              if (_positionFilter != 'All')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.3),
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
                    ).colorScheme.shadow.withValues(alpha: 0.05),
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
              padding: const EdgeInsets.all(16),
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
                    ).colorScheme.shadow.withValues(alpha: 0.05),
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
                  const SizedBox(height: 16),
                  Column(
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
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[600]!
                                : Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: DropdownButtonFormField<String>(
                          value: _positionFilter,
                          decoration: InputDecoration(
                            labelText: 'Select Position',
                            labelStyle: TextStyle(
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                          ),
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          items: ['All', 'GK', 'DEF', 'MID', 'FWD'].map((pos) {
                            return DropdownMenuItem(
                              value: pos,
                              child: Row(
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
                                    pos == 'All' ? 'All Positions' : pos,
                                    style: TextStyle(
                                      color: pos == 'All'
                                          ? (Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? Colors.grey[400]
                                                : Colors.grey[600])
                                          : _getPositionColor(pos),
                                      fontWeight: pos == 'All'
                                          ? FontWeight.w500
                                          : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _positionFilter = value!;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (_positionFilter != 'All')
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.filter_list,
                    size: 14,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Active Filters: ',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_positionFilter != 'All')
                    Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getPositionColor(_positionFilter),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _positionFilter,
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _positionFilter = 'All';
                      });
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      'Clear',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
              'No players found',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[600],
                fontWeight: FontWeight.w500,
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
          return _PlayerCard(player: player);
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

  // Show team summary dialog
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
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.isMobile(context)
                ? double.infinity
                : Responsive.isTablet(context)
                ? 700.0
                : 900.0, // Larger width for desktop
            maxHeight: Responsive.isMobile(context)
                ? MediaQuery.of(context).size.height * 0.7
                : Responsive.isTablet(context)
                ? MediaQuery.of(context).size.height * 0.65
                : 650.0, // Fixed smaller height for desktop to appear centered
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Formation Section
                Container(
                  padding: Responsive.responsivePadding(context),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.sports_soccer,
                            color: AppTheme.primaryColor,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          SizedBox(
                            width: Responsive.responsiveSpacing(context),
                          ),
                          Text(
                            'Formation',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 18,
                                desktop: 20,
                              ),
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      Text(
                        _selectedFormation?.name ?? 'Not Selected',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 18,
                            tablet: 20,
                            desktop: 22,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_selectedFormation != null) ...[
                        SizedBox(height: Responsive.responsiveSpacing(context)),
                        Text(
                          'Position Requirements:',
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 0.75,
                        ),
                        ..._selectedFormation!.positions.entries.map((entry) {
                          final currentCount = _teamController.selected
                              .where((p) => p.position == entry.key)
                              .length;
                          final isComplete = currentCount >= entry.value;
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom:
                                  Responsive.responsiveSpacing(context) * 0.25,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _getPositionIconFromMainClass(entry.key),
                                  color: isComplete
                                      ? Colors.green
                                      : Colors.grey,
                                  size:
                                      Responsive.responsiveIconSize(context) *
                                      0.8,
                                ),
                                SizedBox(
                                  width: Responsive.responsiveSpacing(context),
                                ),
                                Text(
                                  '${entry.key}: $currentCount/${entry.value}',
                                  style: TextStyle(
                                    color: isComplete
                                        ? Colors.green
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
                                  ),
                                ),
                                if (isComplete)
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                    size:
                                        Responsive.responsiveIconSize(context) *
                                        0.8,
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ],
                  ),
                ),

                SizedBox(height: Responsive.responsiveSpacing(context) * 2),

                // Coach Section
                Container(
                  padding: Responsive.responsivePadding(context),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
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
                          Icon(
                            Icons.person,
                            color: Colors.orange,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          SizedBox(
                            width: Responsive.responsiveSpacing(context),
                          ),
                          Text(
                            'Coach',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 18,
                                desktop: 20,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      Text(
                        _selectedCoach?.name ?? 'Not Selected',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 18,
                            tablet: 20,
                            desktop: 22,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_selectedCoach != null) ...[
                        SizedBox(height: Responsive.responsiveSpacing(context)),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selectedCoach!.teamName} • ${_selectedCoach!.style} Style',
                              style: TextStyle(
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 14,
                                  tablet: 15,
                                  desktop: 16,
                                ),
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                            SizedBox(
                              height:
                                  Responsive.responsiveSpacing(context) * 0.75,
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal:
                                    Responsive.responsiveSpacing(context) *
                                    0.75,
                                vertical:
                                    Responsive.responsiveSpacing(context) * 0.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${_selectedCoach!.ratingDisplay}★',
                                style: TextStyle(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 12,
                                    tablet: 13,
                                    desktop: 14,
                                  ),
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 0.75,
                        ),
                        Text(
                          'Cost: ${_selectedCoach!.pointsDisplay}',
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                SizedBox(height: Responsive.responsiveSpacing(context) * 2),

                // Team Section
                Container(
                  padding: Responsive.responsivePadding(context),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.green.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.people,
                            color: Colors.green,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          SizedBox(
                            width: Responsive.responsiveSpacing(context),
                          ),
                          Text(
                            'Team Progress',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 18,
                                desktop: 20,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Selected',
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 12,
                                      tablet: 13,
                                      desktop: 14,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_teamController.selected.length}/11',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 24,
                                      tablet: 26,
                                      desktop: 28,
                                    ),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Total Team',
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 12,
                                      tablet: 13,
                                      desktop: 14,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_teamController.totalTeamSize}/14',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 24,
                                      tablet: 26,
                                      desktop: 28,
                                    ),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: _teamController.selected.length / 11,
                          backgroundColor: Colors.green.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Colors.green,
                          ),
                          minHeight: 8,
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: Responsive.responsiveSpacing(context) * 2),

                // Substitutes Section
                Container(
                  padding: Responsive.responsivePadding(context),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.purple.withValues(alpha: 0.2)
                        : Colors.purple.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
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
                          Icon(
                            Icons.swap_horiz,
                            color: Colors.purple,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          SizedBox(
                            width: Responsive.responsiveSpacing(context),
                          ),
                          Text(
                            'Substitutes',
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 18,
                                desktop: 20,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Substitutes',
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 12,
                                      tablet: 13,
                                      desktop: 14,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_teamController.substitutes.length}/3',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 24,
                                      tablet: 26,
                                      desktop: 28,
                                    ),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Total Team',
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 12,
                                      tablet: 13,
                                      desktop: 14,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_teamController.totalTeamSize}/14',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 24,
                                      tablet: 26,
                                      desktop: 28,
                                    ),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: Responsive.responsiveSpacing(context) * 1.5,
                      ),
                      if (_teamController.substitutes.isNotEmpty) ...[
                        Text(
                          'Substitute Players:',
                          style: TextStyle(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: Responsive.responsiveSpacing(context)),
                        ..._teamController.substitutes
                            .map(
                              (player) => Padding(
                                padding: EdgeInsets.only(
                                  bottom:
                                      Responsive.responsiveSpacing(context) *
                                      0.75,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _getPositionIconFromMainClass(
                                        player.position,
                                      ),
                                      color: Colors.purple,
                                      size:
                                          Responsive.responsiveIconSize(
                                            context,
                                          ) *
                                          0.8,
                                    ),
                                    SizedBox(
                                      width: Responsive.responsiveSpacing(
                                        context,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${player.name} (${player.position})',
                                        style: TextStyle(
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 14,
                                                tablet: 15,
                                                desktop: 16,
                                              ),
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      player.pointsDisplay,
                                      style: TextStyle(
                                        fontSize: Responsive.responsiveFontSize(
                                          context,
                                          mobile: 12,
                                          tablet: 13,
                                          desktop: 14,
                                        ),
                                        fontWeight: FontWeight.w600,
                                        color: Colors.purple[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: TextStyle(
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
    );
  }

  // Show drafting points details dialog

  // Show coach selection dialog
  void _showCoachDialog() {
    Coach? tempSelectedCoach = _selectedCoach;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.person, color: Colors.orange),
                const SizedBox(width: 8),
                Text(
                  'Select Coach',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            content: responsiveDialogContent(
              context,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Coach>(
                    value: tempSelectedCoach,
                    decoration: InputDecoration(
                      labelText: 'Coach',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: _coaches.map((coach) {
                      return DropdownMenuItem(
                        value: coach,
                        child: Text(
                          '${coach.name} (${coach.teamShortName})',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setDialogState(() {
                        tempSelectedCoach = value;
                      });
                      if (value != null) {
                        _teamController.selectCoach(value);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  if (tempSelectedCoach != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.orange.withValues(alpha: 0.2)
                            : Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Coach Details',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[700],
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildCoachDetailRow(
                            'Team',
                            tempSelectedCoach!.teamName,
                          ),
                          _buildCoachDetailRow(
                            'Style',
                            tempSelectedCoach!.style,
                          ),
                          _buildCoachDetailRow(
                            'Experience',
                            '${tempSelectedCoach!.experienceYears} years',
                          ),
                          _buildCoachDetailRow(
                            'Rating',
                            '${tempSelectedCoach!.ratingDisplay}★',
                          ),
                          _buildCoachDetailRow(
                            'Cost',
                            tempSelectedCoach!.pointsDisplay,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (tempSelectedCoach != null) {
                    setState(() {
                      _selectedCoach = tempSelectedCoach;
                    });
                    Navigator.of(context).pop();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
                child: Text('Select', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCoachDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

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
  void _showFormationDialog() {
    // Find the matching formation object from _formations list to avoid dropdown crash
    Formation? tempSelectedFormation;
    try {
      tempSelectedFormation = _formations.firstWhere(
        (f) => f.name == _selectedFormation?.name,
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
                const Text('Select Formation'),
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
                        child: Text(formation.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setDialogState(() {
                        tempSelectedFormation = value;
                      });
                      if (value != null) {
                        _teamController.selectFormation(value);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  if (tempSelectedFormation != null) ...[
                    Text(
                      'Position Requirements:',
                      style: TextStyle(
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
                      final isComplete = currentCount >= entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              _getPositionIconFromMainClass(entry.key),
                              color: isComplete ? Colors.green : Colors.grey,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${entry.key}: $currentCount/${entry.value}',
                                style: TextStyle(
                                  color: isComplete
                                      ? Colors.green
                                      : Colors.grey[600],
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (isComplete)
                              Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 16,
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
                              value: _teamController.formationProgress,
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
                          '${(_teamController.formationProgress * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _selectedFormation = tempSelectedFormation;
                  });
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Apply'),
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

  const _PlayerCard({required this.player});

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
    if (selectedFormation == null) return false;

    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected
        .where((p) => p.position == position)
        .length;

    return currentCount >= requiredCount;
  }

  String _getPositionStatus(
    String position,
    TeamController teamController,
    Formation? selectedFormation,
  ) {
    if (selectedFormation == null) return '';

    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected
        .where((p) => p.position == position)
        .length;

    if (currentCount >= requiredCount) {
      return 'Position Full';
    }
    return '${currentCount}/${requiredCount}';
  }

  bool _canAddPlayer(
    String position,
    TeamController teamController,
    Formation? selectedFormation,
    bool isInTeam,
  ) {
    if (isInTeam) return true; // Can always remove if already in team

    // Check if we already have 11 players in starting XI
    if (teamController.selected.length >= 11) {
      return false;
    }

    if (selectedFormation == null)
      return true; // Can add if no formation selected

    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected
        .where((p) => p.position == position)
        .length;

    return currentCount < requiredCount;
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
                    color: AppTheme.primaryColor.withValues(alpha: 0.3),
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
                    ? 12
                    : Responsive.isTablet(context)
                    ? 14
                    : 16,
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
                            ).withValues(alpha: 0.1),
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
                    if (selectedFormation != null) ...[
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
                              ? Colors.red.withValues(alpha: 0.1)
                              : Colors.green.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isPositionFull
                                ? Colors.red.withValues(alpha: 0.3)
                                : Colors.green.withValues(alpha: 0.3),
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
                      message:
                          !_canAddPlayer(
                                player.position,
                                teamController,
                                selectedFormation,
                                isInTeam,
                              ) &&
                              !isInTeam
                          ? 'Position ${player.position} is full'
                          : '',
                      child: Obx(
                        () => ElevatedButton(
                          onPressed:
                              _canAddPlayer(
                                    player.position,
                                    teamController,
                                    selectedFormation,
                                    isInTeam,
                                  ) &&
                                  !teamController.isPlayerOperationLoading.value
                              ? () async {
                                  if (isInTeam) {
                                    await teamController.removePlayer(
                                      player.id,
                                    );
                                  } else {
                                    await teamController.addPlayer(player);
                                  }
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isInTeam
                                ? Colors.red
                                : (_canAddPlayer(
                                        player.position,
                                        teamController,
                                        selectedFormation,
                                        isInTeam,
                                      )
                                      ? AppTheme.accentColor
                                      : Colors.grey),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.withValues(
                              alpha: 0.5,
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
                        ),
                      ),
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
                      child: ElevatedButton(
                        onPressed: teamController.isSubstitutesFull
                            ? null
                            : () => teamController.addSubstitute(player),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: teamController.isSubstitutesFull
                              ? Colors.grey
                              : const Color.fromARGB(255, 103, 167, 40),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.withValues(
                            alpha: 0.5,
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
