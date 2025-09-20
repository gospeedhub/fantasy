import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/formation_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/coach_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/drafting_points_controller.dart';
import '../../controllers/team_management_controller.dart';
import '../../services/activity_tracking_service.dart';
import 'team_preview_screen.dart';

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

  Future<void> _autoSaveDraftOnExit() async {
    try {
      if (_teamController.selected.isNotEmpty ||
          _teamController.substitutes.isNotEmpty ||
          _teamController.selectedFormation.value != null ||
          _teamController.selectedCoach.value != null) {
        await _teamController.autoSaveDraftTeam();
        if (kDebugMode) {
          print('[SUCCESS] Team builder: Draft auto-saved on exit');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('[ERROR] Team builder: Error auto-saving draft on exit: $e');
      }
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
      Get.snackbar(
        'Team Builder Loaded',
        'Loaded ${players.length} players from $dataSource',
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );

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
      Get.snackbar(
        'Error',
        'Failed to load data: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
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

  List<Widget>? _buildSaveTeamButton() {
    return [
      Obx(() {
        // Only show save button if team formation is complete
        if (!_teamController.isFormationComplete) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            onPressed: () async {
              // Check if team formation is complete before proceeding
              if (!_teamController.isFormationComplete) {
                Get.snackbar(
                  'Incomplete Team',
                  'Please complete your team formation (11 players required) before saving.',
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                  duration: const Duration(milliseconds: 1500),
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

                final success = await _teamController.saveGeneralFantasyTeam();

                // Close loading dialog
                Get.back();

                if (success) {
                  // Mark that team was just saved for processing state
                  try {
                    final teamManagementController = Get.find<TeamManagementController>();
                    teamManagementController.markTeamJustSaved();
                  } catch (e) {
                    print('[DEBUG] Could not mark team as just saved: $e');
                  }
                  
                  // Show success message
                  Get.snackbar(
                    'Success',
                    'Team "${_teamController.teamName.value}" saved successfully!',
                    backgroundColor: Colors.green,
                    colorText: Colors.white,
                    duration: const Duration(milliseconds: 1500),
                  );

                  // Wait a moment for the snackbar to show, then navigate to main screen with My Team tab
                  await Future.delayed(const Duration(milliseconds: 300));
                  Get.offAllNamed(
                    '/main',
                    arguments: {'initialIndex': 1},
                  ); // Navigate to MainScreen with My Team tab
                } else {
                  // Show error message
                  Get.snackbar(
                    'Error',
                    'Failed to save team. Please try again.',
                    backgroundColor: Colors.red,
                    colorText: Colors.white,
                    duration: const Duration(milliseconds: 1500),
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
                  duration: const Duration(milliseconds: 1500),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            icon: const Icon(Icons.save),
            label: const Text('Save Team'),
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
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
          Icon(Icons.lightbulb_outline, color: AppTheme.primaryColor, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Build your fantasy team: Choose formation, draft players, and preview your squad',
              style: TextStyle(
                fontSize: 13,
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
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
            size: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'You can only select players from ${widget.selectedTeamName}. Players from other teams will be blocked.',
              style: TextStyle(
                fontSize: 13,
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
    return Positioned(
      bottom: 16,
      right: 16,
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                'Team Summary',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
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
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: Text(
          widget.selectedTeamId != null
              ? 'Draft ${widget.selectedTeamName} Team'
              : widget.leagueId != null
              ? 'Draft Your Team'
              : 'Team Builder',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sports_soccer, color: Colors.white),
            tooltip: 'Formation Settings',
            onSelected: (value) {
              if (value == 'formation') {
                _showFormationDialog();
              } else if (value == 'coach') {
                _showCoachDialog();
              } else if (value == 'budget') {
                _showBudgetDialog();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'formation',
                child: Row(
                  children: [
                    Icon(Icons.sports_soccer, color: AppTheme.primaryColor),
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
              PopupMenuItem(
                value: 'budget',
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet,
                      color: AppTheme.accentColor,
                    ),
                    const SizedBox(width: 8),
                    const Text('Budget'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.preview),
            onPressed: () => Get.to(() => const TeamPreviewScreen()),
            tooltip: 'View Team',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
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
      persistentFooterButtons: _buildSaveTeamButton(),
    );
  }

  Widget _buildSearchAndFilters() {
    return Container(
      key: const ValueKey('search_and_filters'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: _showSearch ? AppTheme.primaryColor : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showSearch
                        ? AppTheme.primaryColor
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search,
                          color: _showSearch ? Colors.white : Colors.grey[600],
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Search',
                          style: TextStyle(
                            color: _showSearch
                                ? Colors.white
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
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: _showFilters ? AppTheme.accentColor : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showFilters
                        ? AppTheme.accentColor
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list,
                          color: _showFilters ? Colors.white : Colors.grey[600],
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Filter',
                          style: TextStyle(
                            color: _showFilters
                                ? Colors.white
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
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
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
                  hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppTheme.primaryColor,
                    size: 18,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            color: Colors.grey[500],
                            size: 16,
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
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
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
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: DropdownButtonFormField<String>(
                          value: _positionFilter,
                          decoration: InputDecoration(
                            labelText: 'Select Position',
                            labelStyle: TextStyle(
                              color: Colors.grey[600],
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
                                          ? Colors.grey[600]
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
            Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No players found',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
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
            Icon(Icons.dashboard, color: AppTheme.primaryColor),
            const SizedBox(width: 8),
            const Text('Team Summary'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.7,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Formation Section
                Container(
                  padding: const EdgeInsets.all(16),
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
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Formation',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _selectedFormation?.name ?? 'Not Selected',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_selectedFormation != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Position Requirements:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 4),
                        ..._selectedFormation!.positions.entries.map((entry) {
                          final currentCount = _teamController.selected
                              .where((p) => p.position == entry.key)
                              .length;
                          final isComplete = currentCount >= entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Row(
                              children: [
                                Icon(
                                  _getPositionIconFromMainClass(entry.key),
                                  color: isComplete
                                      ? Colors.green
                                      : Colors.grey,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${entry.key}: $currentCount/${entry.value}',
                                  style: TextStyle(
                                    color: isComplete
                                        ? Colors.green
                                        : Colors.grey[600],
                                    fontSize: 14,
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
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Coach Section
                Container(
                  padding: const EdgeInsets.all(16),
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
                          Icon(Icons.person, color: Colors.orange, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Coach',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _selectedCoach?.name ?? 'Not Selected',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_selectedCoach != null) ...[
                        const SizedBox(height: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selectedCoach!.teamName} • ${_selectedCoach!.style} Style',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${_selectedCoach!.ratingDisplay}★',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Cost: ${_selectedCoach!.pointsDisplay}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Budget Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.accentColor],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Budget Status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Used',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  _teamController.usedBudgetDisplay,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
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
                                  'Remaining',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  _teamController.remainingBudgetDisplay,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: _teamController.usedBudgetPercent,
                          backgroundColor: Colors.white.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                          minHeight: 8,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // NEW: Drafting Points Section
                Obx(() {
                  final draftingController =
                      _safeFind<DraftingPointsController>();

                  if (draftingController == null) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Loading drafting points...',
                        style: TextStyle(color: Colors.grey),
                      ),
                    );
                  }

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppTheme.primaryColor, AppTheme.accentColor],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Drafting Points',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'Used',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    '${_teamController.usedBudget}/50',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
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
                                    'Available',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    '${_teamController.remainingBudget}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: draftingController.usagePercentage,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.3,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                            minHeight: 8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${(draftingController.usagePercentage * 100).toStringAsFixed(0)}% used',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // Team Section
                Container(
                  padding: const EdgeInsets.all(16),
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
                          Icon(Icons.people, color: Colors.green, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Team Progress',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Selected',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '${_teamController.selected.length}/11',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: 24,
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
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '${_teamController.totalTeamSize}/14',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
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

                const SizedBox(height: 16),

                // Substitutes Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.purple.withValues(alpha: 0.1),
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
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Substitutes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'Substitutes',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '${_teamController.substitutes.length}/3',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: 24,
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
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '${_teamController.totalTeamSize}/14',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_teamController.substitutes.isNotEmpty) ...[
                        Text(
                          'Substitute Players:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ..._teamController.substitutes
                            .map(
                              (player) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      _getPositionIconFromMainClass(
                                        player.position,
                                      ),
                                      color: Colors.purple,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${player.name} (${player.position})',
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                    Text(
                                      player.pointsDisplay,
                                      style: TextStyle(
                                        fontSize: 12,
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
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Show drafting points details dialog
  void _showBudgetDialog() {
    showDialog(
      context: context,
      builder: (context) => Obx(() {
        final draftingController = _safeFind<DraftingPointsController>();

        if (draftingController == null) {
          return AlertDialog(
            title: const Text('Loading...'),
            content: const CircularProgressIndicator(),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        }

        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.account_balance_wallet, color: AppTheme.accentColor),
              const SizedBox(width: 8),
              const Text('Drafting Points Details'),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drafting Points Overview
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.accentColor],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _BudgetMetric(
                              label: 'Used Points',
                              value: '${_teamController.usedBudget}/50',
                              color: Colors.white,
                              icon: Icons.trending_up,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: _teamController.usedBudgetPercent,
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.3,
                                    ),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${(_teamController.usedBudgetPercent * 100).toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _BudgetMetric(
                              label: 'Available Points',
                              value: '${_teamController.remainingBudget}',
                              color: Colors.white,
                              icon: Icons.trending_down,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _getBudgetStatusColor().withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _teamController.budgetStatus,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Team Stats
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      icon: Icons.people,
                      label: 'Players',
                      value: '${_teamController.selected.length}/11',
                      color: Colors.blue,
                    ),
                    if (_teamController.selected.isNotEmpty)
                      _buildStatItem(
                        icon: Icons.sports_soccer,
                        label: 'Formation',
                        value: _teamController.formationDisplay,
                        color: Colors.green,
                      ),
                    if (_teamController.selected.isNotEmpty)
                      _buildStatItem(
                        icon: Icons.stars,
                        label: 'Avg Points',
                        value:
                            '${_teamController.averagePlayerPoints.toStringAsFixed(0)}',
                        color: Colors.orange,
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      }),
    );
  }

  // Helper method to get drafting points status color
  Color _getBudgetStatusColor() {
    if (_teamController.remainingBudget == 0) return Colors.red;
    if (_teamController.usedBudgetPercent >= 0.9) return Colors.orange;
    if (_teamController.usedBudgetPercent >= 0.7) return Colors.yellow;
    return Colors.green;
  }

  // Helper method for building stat items in budget dialog
  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            color: color,
            fontWeight: FontWeight.bold,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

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
                const Text('Select Coach'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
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
                        child: Text('${coach.name} (${coach.teamShortName})'),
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
                        color: Colors.orange.withValues(alpha: 0.1),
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
                child: const Text('Select'),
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
              color: Colors.grey[700],
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 14, color: Colors.black87),
          ),
        ],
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
                Icon(Icons.sports_soccer, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                const Text('Select Formation'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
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

  // Helper method to safely find controllers
  T? _safeFind<T>() {
    try {
      return Get.find<T>();
    } catch (e) {
      return null;
    }
  }
}

class _BudgetMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _BudgetMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: color.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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

      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Player photo
              Container(
                width: 50,
                height: 50,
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
                              color: Colors.grey[200],
                              child: Icon(
                                Icons.person,
                                size: 28,
                                color: Colors.grey[600],
                              ),
                            );
                          },
                        )
                      : Container(
                          color: Colors.grey[200],
                          child: Icon(
                            Icons.person,
                            size: 28,
                            color: Colors.grey[600],
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),

              // Player info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 3),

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
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _getPositionColorFromPlayerCard(
                                player.position,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            player.teamShortName,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          player.formDisplay,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Age and cost row
                    Row(
                      children: [
                        Text(
                          'Age: ${player.age}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Cost: ${player.pointsDisplay} points',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                    if (selectedFormation != null) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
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
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: isPositionFull ? Colors.red : Colors.green,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Points display
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: player.pointsColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: player.pointsColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      player.pointsDisplay,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: player.pointsColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Button
                  SizedBox(
                    width: 70,
                    height: 32,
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                          ),
                          child: Text(
                            isInTeam ? 'Remove' : 'Add',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!isInTeam &&
                      !teamController.isInSubstitutes(player.id)) ...[
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 70,
                      height: 24,
                      child: ElevatedButton(
                        onPressed: teamController.isSubstitutesFull
                            ? null
                            : () => teamController.addSubstitute(player),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.withValues(
                            alpha: 0.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                        ),
                        child: Text(
                          'Sub',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (teamController.isInSubstitutes(player.id)) ...[
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 70,
                      height: 24,
                      child: ElevatedButton(
                        onPressed: () =>
                            teamController.removeSubstitute(player.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                        ),
                        child: Text(
                          'Remove',
                          style: const TextStyle(
                            fontSize: 9,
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
