import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../models/formation_model.dart';
import '../../models/premier_league_player_model.dart';
import '../../models/coach_model.dart';
import '../../services/premier_league_service.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/league_controller.dart';
import 'team_preview_screen.dart';

class TeamBuilderScreen extends StatefulWidget {
  final String? leagueId; // Optional league ID for league team drafting
  
  const TeamBuilderScreen({
    super.key,
    this.leagueId,
  });

  @override
  State<TeamBuilderScreen> createState() => _TeamBuilderScreenState();
}

class _TeamBuilderScreenState extends State<TeamBuilderScreen>
    with TickerProviderStateMixin {
  final PremierLeagueService _service = Get.find<PremierLeagueService>();
  final TeamController _teamController = Get.find<TeamController>();
  final LeagueController _leagueController = Get.find<LeagueController>();
  
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  
  List<Formation> _formations = [];
  Formation? _selectedFormation;
  List<Coach> _coaches = [];
  Coach? _selectedCoach;
  List<PremierLeaguePlayer> _availablePlayers = [];
  bool _isLoading = true;
  String _positionFilter = 'All';
  String _teamFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  List<String> _teams = ['All'];
  bool _showSearch = false;
  bool _showFilters = false;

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
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      // If this is a league team draft, enable league mode and load existing team
      if (widget.leagueId != null) {
        await _teamController.loadLeagueTeam(widget.leagueId!);
      }
      
      final formations = await _service.getFormations();
      final coaches = await _service.getCoaches();
      final players = await _service.getAllPlayers();
      final teams = await _service.getAllTeams();
      
      setState(() {
        _formations = formations;
        _selectedFormation = formations.isNotEmpty ? formations.first : null;
        _coaches = coaches;
        _selectedCoach = coaches.isNotEmpty ? coaches.first : null;
        _availablePlayers = players;
        _teams = ['All', ...teams.map((t) => t.name).toList()];
        _isLoading = false;
      });
      
      // Set default formation and coach in team controller
      if (_selectedFormation != null) {
        _teamController.selectFormation(_selectedFormation!);
      }
      if (_selectedCoach != null) {
        _teamController.selectCoach(_selectedCoach!);
      }
      
      _animationController.forward();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<PremierLeaguePlayer> get _filteredPlayers {
    return _availablePlayers.where((player) {
      final matchesSearch = player.name.toLowerCase()
          .contains(_searchController.text.toLowerCase());
      final matchesPosition = _positionFilter == 'All' || 
          player.position == _positionFilter;
      final matchesTeam = _teamFilter == 'All' || 
          player.teamName == _teamFilter;
      
      return matchesSearch && matchesPosition && matchesTeam;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: Text(
          widget.leagueId != null ? 'Draft Your Team' : 'Team Builder',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // Formation Menu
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
                    Icon(Icons.account_balance_wallet, color: AppTheme.accentColor),
                    const SizedBox(width: 8),
                    const Text('Budget'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          // Predictions Button
          IconButton(
            icon: const Icon(Icons.sports_soccer),
            onPressed: () => _showPredictionOptions(context),
            tooltip: 'Predictions',
          ),
          const SizedBox(width: 8),
          // Team Preview Button
          IconButton(
            icon: const Icon(Icons.preview),
            onPressed: () => Get.to(() => const TeamPreviewScreen()),
            tooltip: 'View Team',
          ),
          // Save Team Button (only for league mode)
          if (widget.leagueId != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: _saveTeam,
              child: const Text(
                'Save Team',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                                 Column(
                   children: [
                     _buildInstructionHeader(),
                     _buildSearchAndFilters(),
                     Expanded(child: _buildPlayersList()),
                   ],
                 ),
                _buildCompactStatusBar(),
              ],
            ),
      bottomNavigationBar: widget.leagueId == null ? const MainBottomNav(currentIndex: 2) : null,
      // Action buttons for league mode
      bottomSheet: widget.leagueId != null ? _buildLeagueActionButtons() : null,
    );
  }

  Widget _buildLeagueActionButtons() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Team name display
          Obx(() {
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.sports_soccer,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Team: ${_teamController.teamName.value}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_teamController.currentSavedTeam.value != null)
                    IconButton(
                      onPressed: () => _showTeamNamingDialog().then((name) {
                        if (name != null) {
                          _teamController.setTeamName(name);
                        }
                      }),
                      icon: const Icon(Icons.edit, size: 20),
                      tooltip: 'Edit Team Name',
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _clearTeam,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: Colors.grey[400]!),
                  ),
                  child: const Text('Clear Team'),
                ),
              ),
              const SizedBox(width: 12),
              // Show delete button if team is saved, otherwise show save button
              Obx(() {
                if (_teamController.currentSavedTeam.value != null) {
                  return Expanded(
                    child: OutlinedButton(
                      onPressed: _showDeleteTeamDialog,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Colors.red),
                        foregroundColor: Colors.red,
                      ),
                      child: const Text('Delete Team'),
                    ),
                  );
                } else {
                  return Expanded(
                    child: ElevatedButton(
                      onPressed: _saveTeam,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Save Team'),
                    ),
                  );
                }
              }),
            ],
          ),
        ],
      ),
    );
  }

  void _clearTeam() {
    _teamController.clearAllTeamData();
    Get.snackbar(
      'Team Cleared', 
      'Your team has been reset',
      backgroundColor: Colors.orange,
      colorText: Colors.white,
    );
  }

  void _saveTeam() async {
    if (!_teamController.isFormationComplete) {
      Get.snackbar(
        'Incomplete Team', 
        'Please complete your team formation (11 players required)',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    if (_teamController.remainingBudget < 0) {
      Get.snackbar(
        'Budget Exceeded', 
        'Your team exceeds the 50-point budget limit',
        backgroundColor: Colors.red,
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

    // Set loading state
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔄 TeamBuilder: Starting team save process...');
      
      // Save the team to Firestore using the new method
      final success = await _teamController.saveTeamToFirestore(widget.leagueId!);
      
      print('✅ TeamBuilder: Team save completed with success: $success');
      
      if (success) {
        // Show success message
        Get.snackbar(
          'Success', 
          'Team "${_teamController.teamName.value}" saved successfully!',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
        
        // Wait a bit for the snackbar to show, then navigate back
        await Future.delayed(const Duration(milliseconds: 1500));
        
        // Navigate back to league dashboard
        Get.back();
      } else {
        // Show error message
        Get.snackbar(
          'Error', 
          'Failed to save team. Please try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      print('❌ TeamBuilder: Error saving team: $e');
      
      // Show error message
      Get.snackbar(
        'Error', 
        'Failed to save team: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      // Always clear loading state
      setState(() {
        _isLoading = false;
      });
    }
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

    // Summary button showing team overview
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
          Icon(
            Icons.lightbulb_outline,
            color: AppTheme.primaryColor,
            size: 18,
          ),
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

  Widget _buildSearchAndFilters() {
    return Container(
      key: const ValueKey('search_and_filters'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Control Icons Row
          Row(
            children: [
              // Search Toggle Button
              Container(
                decoration: BoxDecoration(
                  color: _showSearch ? AppTheme.primaryColor : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showSearch ? AppTheme.primaryColor : Colors.grey[300]!,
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                            color: _showSearch ? Colors.white : Colors.grey[600],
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
              
              // Filter Toggle Button
              Container(
                decoration: BoxDecoration(
                  color: _showFilters ? AppTheme.accentColor : Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _showFilters ? AppTheme.accentColor : Colors.grey[300]!,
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                            color: _showFilters ? Colors.white : Colors.grey[600],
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
              
              // Active Filters Indicator
              if (_positionFilter != 'All' || _teamFilter != 'All')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                        '${(_positionFilter != 'All' ? 1 : 0) + (_teamFilter != 'All' ? 1 : 0)} Active',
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
          
          // Search Bar (Collapsible)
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
                  hintStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 13,
                  ),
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
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
          ],
          
          // Filter Options (Collapsible)
          if (_showFilters) ...[
            const SizedBox(height: 12),
            Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey[300]!,
                  width: 1,
                ),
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
                  // Filter Header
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
                            _teamFilter = 'All';
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                  
                                     // Filter Controls - Position Filter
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
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                                       color: pos == 'All' ? Colors.grey[600] : _getPositionColor(pos),
                                       fontWeight: pos == 'All' ? FontWeight.w500 : FontWeight.w600,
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
                   
                   const SizedBox(height: 16),
                   
                   // Filter Controls - Team Filter
                   Column(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       Text(
                  'Team',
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
                            value: _teamFilter,
                            decoration: InputDecoration(
                              labelText: 'Select Team',
                              labelStyle: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            ),
                           style: TextStyle(
                             color: AppTheme.primaryColor,
                             fontSize: 12,
                             fontWeight: FontWeight.w600,
                           ),
                           items: _teams.map((team) {
                             return DropdownMenuItem(
                               value: team,
                               child: Text(
                                 team == 'All' ? 'All Teams' : team,
                                 style: TextStyle(
                                   color: team == 'All' ? Colors.grey[600] : AppTheme.primaryColor,
                                   fontWeight: team == 'All' ? FontWeight.w500 : FontWeight.w600,
                                   fontSize: 12,
                                 ),
                                 overflow: TextOverflow.ellipsis,
                               ),
                             );
                           }).toList(),
                           onChanged: (value) {
                    setState(() {
                               _teamFilter = value!;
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
          
          // Active Filters Summary (Always visible when filters are active)
          if (_positionFilter != 'All' || _teamFilter != 'All')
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
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                  if (_teamFilter != 'All')
                    Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _teamFilter,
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
                        _teamFilter = 'All';
                      });
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
              size: 64,
              color: Colors.grey[400],
            ),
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
              style: TextStyle(
                color: Colors.grey[500],
              ),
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
          return _PlayerCard(
            player: player,
          );
        },
      ),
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
                          _buildCoachDetailRow('Team', tempSelectedCoach!.teamName),
                          _buildCoachDetailRow('Style', tempSelectedCoach!.style),
                          _buildCoachDetailRow('Experience', '${tempSelectedCoach!.experienceYears} years'),
                          _buildCoachDetailRow('Rating', '${tempSelectedCoach!.ratingDisplay}★'),
                          _buildCoachDetailRow('Cost', tempSelectedCoach!.pointsDisplay),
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
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // Show formation selection dialog
  void _showFormationDialog() {
    Formation? tempSelectedFormation = _selectedFormation;
    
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
                      final currentCount = _teamController.selected.where((p) => p.position == entry.key).length;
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
                                  color: isComplete ? Colors.green : Colors.grey[600],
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
                              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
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
                        Icon(Icons.sports_soccer, color: AppTheme.primaryColor, size: 20),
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
                        final currentCount = _teamController.selected.where((p) => p.position == entry.key).length;
                        final isComplete = currentCount >= entry.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Row(
                            children: [
                              Icon(
                                _getPositionIconFromMainClass(entry.key),
                                color: isComplete ? Colors.green : Colors.grey,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${entry.key}: $currentCount/${entry.value}',
                                style: TextStyle(
                                  color: isComplete ? Colors.green : Colors.grey[600],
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
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                        Icon(Icons.account_balance_wallet, color: Colors.white, size: 20),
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
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),
              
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
                                'Progress',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                '${(_teamController.selected.length / 11 * 100).toStringAsFixed(0)}%',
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
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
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
                        Icon(Icons.swap_horiz, color: Colors.purple, size: 20),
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
                                '${_teamController.substitutes.length}/6',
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
                                '${_teamController.totalTeamSize}/17',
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
                      ..._teamController.substitutes.map((player) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              _getPositionIconFromMainClass(player.position),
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
                      )).toList(),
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

  // Show budget details dialog
  void _showBudgetDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.account_balance_wallet, color: AppTheme.accentColor),
            const SizedBox(width: 8),
            const Text('Budget Details'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Budget Overview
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
                            value: _teamController.usedBudgetDisplay,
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
                                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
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
                            label: 'Remaining Points',
                            value: _teamController.remainingBudgetDisplay,
                            color: Colors.white,
                            icon: Icons.trending_down,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: _teamController.budgetStatusColor.withValues(alpha: 0.9),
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
                      value: '${_teamController.averagePlayerPoints.toStringAsFixed(0)}',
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
      ),
    );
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

  // Helper method to get position icon
  IconData _getPositionIcon(String position) {
    switch (position) {
      case 'GK':
        return Icons.sports_soccer;
      case 'DEF':
        return Icons.shield;
      case 'MID':
        return Icons.trending_up;
      case 'FWD':
        return Icons.flash_on;
      default:
        return Icons.person;
    }
  }

  // Helper method to get position color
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

  void _showPredictionOptions(BuildContext context) {
    try {
      final leagueController = Get.find<LeagueController>();
      if (leagueController.userLeagues.isEmpty) {
        Get.snackbar(
          'No Leagues',
          'You need to join a league first to make predictions',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
        return;
      }

      if (leagueController.userLeagues.length == 1) {
        final league = leagueController.userLeagues.first;
        Get.toNamed('/predictions/dashboard', arguments: {
          'leagueId': league.id,
          'leagueName': league.name,
        });
      } else {
        showModalBottomSheet(
          context: context,
          builder: (context) => Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Select League for Predictions',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                ...leagueController.userLeagues.map((league) => ListTile(
                  leading: const Icon(Icons.leaderboard),
                  title: Text(league.name),
                  subtitle: Text('${league.currentParticipants}/${league.maxParticipants} members'),
                  onTap: () {
                    Navigator.pop(context);
                    Get.toNamed('/predictions/dashboard', arguments: {
                      'leagueId': league.id,
                      'leagueName': league.name,
                    });
                  },
                )).toList(),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Unable to access leagues. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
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

  void _showDeleteTeamDialog() {
    showDialog(
      context: Get.context!,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text(
          'Are you sure you want to delete your team? This action cannot be undone.'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final success = await _teamController.deleteTeamFromFirestore(widget.leagueId!);
              if (success) {
                Get.snackbar(
                  'Team Deleted',
                  'Your team has been deleted.',
                  snackPosition: SnackPosition.BOTTOM,
                  backgroundColor: Colors.green,
                  colorText: Colors.white,
                );
                Get.back(); // Close the dialog
                Get.back(); // Navigate back to league dashboard
              } else {
                Get.snackbar(
                  'Error',
                  'Failed to delete team. Please try again.',
                  snackPosition: SnackPosition.BOTTOM,
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
              }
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color.withValues(alpha: 0.8), size: 16),
        const SizedBox(height: 2),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.8),
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final PremierLeaguePlayer player;

  const _PlayerCard({
    required this.player,
  });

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

  bool _isPositionFull(String position, TeamController teamController, Formation? selectedFormation) {
    if (selectedFormation == null) return false;
    
    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected.where((p) => p.position == position).length;
    
    return currentCount >= requiredCount;
  }

  String _getPositionStatus(String position, TeamController teamController, Formation? selectedFormation) {
    if (selectedFormation == null) return '';
    
    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected.where((p) => p.position == position).length;
    
    if (currentCount >= requiredCount) {
      return 'Position Full';
    }
    return '${currentCount}/${requiredCount}';
  }

  bool _canAddPlayer(String position, TeamController teamController, Formation? selectedFormation, bool isInTeam) {
    if (isInTeam) return true; // Can always remove if already in team
    if (selectedFormation == null) return true; // Can add if no formation selected
    
    final requiredCount = selectedFormation.positions[position] ?? 0;
    final currentCount = teamController.selected.where((p) => p.position == position).length;
    
    return currentCount < requiredCount;
  }

  @override
  Widget build(BuildContext context) {
    final TeamController teamController = Get.find<TeamController>();
    
    return Obx(() {
      final isInTeam = teamController.isInTeam(player.id);
      final selectedFormation = teamController.selectedFormation.value;
      final isPositionFull = _isPositionFull(player.position, teamController, selectedFormation);
      final positionStatus = _getPositionStatus(player.position, teamController, selectedFormation);
      
      return Card(
      margin: const EdgeInsets.only(bottom: 12),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
          padding: const EdgeInsets.all(12), // Reduced padding
        child: Row(
          children: [
              // Player photo - made smaller
            Container(
                width: 50, // Reduced from 60
                height: 50, // Reduced from 60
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
                              size: 28, // Reduced from 32
                              color: Colors.grey[600],
                            ),
                          );
                        },
                      )
                    : Container(
                        color: Colors.grey[200],
                        child: Icon(
                          Icons.person,
                          size: 28, // Reduced from 32
                          color: Colors.grey[600],
                        ),
                      ),
                ),
              ),
              const SizedBox(width: 12), // Reduced from 16
              
              // Player info - made more compact
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    // Player name
                  Text(
                      player.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                        fontSize: 15, // Reduced from 16
                    ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                  ),
                    const SizedBox(height: 3), // Reduced from 4
                    
                    // Position and team row
                  Row(
                    children: [
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Reduced padding
                        decoration: BoxDecoration(
                            color: _getPositionColorFromPlayerCard(player.position).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8), // Reduced from 12
                        ),
                        child: Text(
                            player.position,
                          style: TextStyle(
                              fontSize: 11, // Reduced from 12
                            fontWeight: FontWeight.bold,
                              color: _getPositionColorFromPlayerCard(player.position),
                          ),
                        ),
                      ),
                        const SizedBox(width: 6), // Reduced from 8
                        Flexible(
                          child: Text(
                            player.teamShortName,
                            style: TextStyle(
                              fontSize: 11, // Reduced from 12
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(width: 6), // Reduced from 8
                        Text(
                          player.formDisplay,
                          style: const TextStyle(fontSize: 14), // Reduced from 16
                      ),
                    ],
                  ),
                    const SizedBox(height: 6), // Reduced from 8
                    
                    // Age and cost row
                  Row(
                    children: [
                      Text(
                          'Age: ${player.age}',
                        style: TextStyle(
                            fontSize: 11, // Reduced from 12
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(width: 12), // Reduced from 16
                                                Flexible(
                          child: Text(
                            'Cost: ${player.pointsDisplay} points',
                            style: TextStyle(
                              fontSize: 11, // Reduced from 12
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                    ],
                    ),
                    
                    // Position status indicator
                    if (selectedFormation != null) ...[
                      const SizedBox(height: 3), // Reduced from 4
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), // Reduced padding
                        decoration: BoxDecoration(
                          color: isPositionFull 
                            ? Colors.red.withValues(alpha: 0.1)
                            : Colors.green.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6), // Reduced from 8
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
                            fontSize: 9, // Reduced from 10
                            fontWeight: FontWeight.w600,
                            color: isPositionFull 
                              ? Colors.red
                              : Colors.green,
                          ),
                        ),
                      ),
                    ],
                ],
              ),
            ),
              
              const SizedBox(width: 8), // Reduced spacing
              
              // Right side - points and button
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Points display - made more compact
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Reduced padding
                    decoration: BoxDecoration(
                      color: player.pointsColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8), // Reduced from 12
                      border: Border.all(
                        color: player.pointsColor.withValues(alpha: 0.3),
                        width: 1,
                ),
              ),
              child: Text(
                      player.pointsDisplay,
                style: TextStyle(
                        fontSize: 14, // Reduced from 16
                  fontWeight: FontWeight.bold,
                        color: player.pointsColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6), // Reduced from 8
                  
                  // Button - made more compact
                  SizedBox(
                    width: 70, // Reduced from 80
                    height: 32, // Reduced from 36
                    child: Tooltip(
                      message: !_canAddPlayer(player.position, teamController, selectedFormation, isInTeam) && !isInTeam
                        ? 'Position ${player.position} is full'
                        : '',
                      child: ElevatedButton(
                        onPressed: _canAddPlayer(player.position, teamController, selectedFormation, isInTeam)
                          ? () {
                              if (isInTeam) {
                                teamController.removePlayer(player.id);
                              } else {
                                teamController.addPlayer(player);
                              }
                            }
                          : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isInTeam 
                            ? Colors.red 
                            : (_canAddPlayer(player.position, teamController, selectedFormation, isInTeam) 
                                ? AppTheme.accentColor 
                                : Colors.grey),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.withValues(alpha: 0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16), // Reduced from 18
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), // Reduced padding
                        ),
                        child: Text(
                          isInTeam ? 'Remove' : 'Add',
                          style: const TextStyle(
                            fontSize: 11, // Reduced from 12
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  // Substitute button
                  if (!isInTeam && !teamController.isInSubstitutes(player.id)) ...[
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
                          disabledBackgroundColor: Colors.grey.withValues(alpha: 0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
                  
                  // Remove from substitutes button
                  if (teamController.isInSubstitutes(player.id)) ...[
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 70,
                      height: 24,
                      child: ElevatedButton(
                        onPressed: () => teamController.removeSubstitute(player.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
