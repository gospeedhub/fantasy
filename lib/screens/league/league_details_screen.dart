import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_controller.dart';
import '../../controllers/team_controller.dart';
import '../../models/league_model.dart';
import '../../models/user_team_model.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';
import '../../services/api_service.dart';

class LeagueDetailsScreen extends StatefulWidget {
  const LeagueDetailsScreen({super.key});

  @override
  State<LeagueDetailsScreen> createState() => _LeagueDetailsScreenState();
}

class _LeagueDetailsScreenState extends State<LeagueDetailsScreen>
    with TickerProviderStateMixin {
  final LeagueController _leagueController = Get.find<LeagueController>();
  final TeamController _teamController = Get.find<TeamController>();
  final ApiService _apiService = Get.find<ApiService>();
  
  late AnimationController _animationController;
  late Animation<double> _slideAnimation;
  
  League? _league;
  UserTeam? _userTeam;
  bool _isLoading = true;
  bool _isOwner = false;
  String _creatorDisplayName = 'N/A';

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _initializeLeague();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _initializeLeague() {
    try {
      final args = Get.arguments;
      if (args is League) {
        _league = args;
        _isOwner = _leagueController.isLeagueOwner(_league!);
        _loadLeagueData();
      } else if (args is String) {
        // League ID passed
        _loadLeagueById(args);
      } else {
        Get.snackbar('Error', 'No league data provided');
        Get.back();
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to load league data: $e');
      Get.back();
    }
  }

  Future<void> _loadLeagueById(String leagueId) async {
    try {
      final league = await _leagueController.getLeagueDetails(leagueId);
      if (league != null) {
        setState(() {
          _league = league;
          _isOwner = _leagueController.isLeagueOwner(_league!);
        });
        _loadLeagueData();
      } else {
        Get.snackbar('Error', 'League not found');
        Get.back();
      }
    } catch (e) {
      Get.snackbar('Error', 'Failed to load league: $e');
      Get.back();
    }
  }

  Future<void> _loadLeagueData() async {
    try {
      // Load user's team in this league
      final team = await _leagueController.loadLeagueTeam(_league!.id);
      
      // Fetch creator's display name
      await _fetchCreatorDisplayName();
      
      setState(() {
        _userTeam = _leagueController.currentTeam.value;
        _isLoading = false;
      });
      _animationController.forward();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error loading league data: $e');
    }
  }

  Future<void> _fetchCreatorDisplayName() async {
    try {
      final userData = await _apiService.getUserDetails(_league!.createdBy);
      setState(() {
        _creatorDisplayName = userData['displayName'] ?? 'Unknown User';
      });
    } catch (e) {
      print('Error fetching creator display name: $e');
      setState(() {
        _creatorDisplayName = 'Unknown User';
      });
    }
  }

  void _draftTeam() {
    Get.toNamed(
      '/league/draft',
      arguments: {'leagueId': _league!.id},
    );
  }

  void _viewTeam() {
    if (_userTeam != null) {
      // Navigate to team preview with the user's team
      Get.toNamed('/team-preview', arguments: _userTeam);
    } else {
      Get.snackbar('No Team', 'You haven\'t drafted a team for this league yet');
    }
  }

  void _viewTeamStatistics() {
    if (_userTeam != null) {
      Get.toNamed('/team-statistics', arguments: {
        'team': _userTeam,
        'leagueId': _league!.id,
      });
    } else {
      Get.snackbar('No Team', 'You haven\'t drafted a team for this league yet');
    }
  }

  bool get _isDraftingOpen {
    return _league?.status == 'drafting';
  }

  @override
  Widget build(BuildContext context) {
    if (_league == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                _buildSliverAppBar(),
                SliverToBoxAdapter(
                  child: FadeTransition(
                    opacity: _slideAnimation,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                                      _buildLeagueInfo(),
            const SizedBox(height: 24),
            _buildTeamSection(),
            if (_isOwner) ...[
              const SizedBox(height: 24),
              _buildOwnerControls(),
            ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 200,
      floating: false,
      pinned: true,
      backgroundColor: AppTheme.primaryColor,
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          _league!.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.primaryColor,
                AppTheme.primaryColor.withOpacity(0.7),
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.emoji_events,
                size: 48,
                color: Colors.white.withOpacity(0.8),
              ),
              const SizedBox(height: 8),
              Text(
                _league!.status.toUpperCase(),
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        onPressed: () => Get.back(),
      ),
      actions: [
        if (_isOwner)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  // TODO: Navigate to edit league
                  break;
                case 'delete':
                  _showDeleteConfirmation();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit),
                    SizedBox(width: 8),
                    Text('Edit League'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete League', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildLeagueInfo() {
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
                  Icons.info_outline,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'League Information',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow('Description', _league!.description),
            _buildInfoRow('Status', _league!.status.toUpperCase()),
            _buildInfoRow('Participants', '${_league!.currentParticipants}/${_league!.maxParticipants}'),
            _buildInfoRow('Created by', _creatorDisplayName),
            _buildInfoRow('Created', _formatDate(_league!.createdAt)),
            if (_league!.isPublic)
              _buildInfoRow('Type', 'Public League')
            else
              _buildInfoRow('Type', 'Private League'),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamSection() {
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
                  'Your Team',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_userTeam != null) ...[
              _buildTeamInfo(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _viewTeam,
                      icon: const Icon(Icons.visibility),
                      label: const Text('View Team'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _viewTeamStatistics,
                      icon: const Icon(Icons.analytics),
                      label: const Text('Statistics'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                'You haven\'t drafted a team for this league yet.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),
              if (_isDraftingOpen)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _draftTeam,
                    icon: const Icon(Icons.add),
                    label: const Text('Draft Team'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Drafting period is closed',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTeamInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            _userTeam!.teamName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Formation: ${_userTeam!.formation.name}',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Players: ${_userTeam!.selectedPlayers.length} starting + ${_userTeam!.substitutes.length} substitutes',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildOwnerControls() {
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
                  Icons.admin_panel_settings,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'League Management',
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
                  child: ElevatedButton.icon(
                    onPressed: () {
                      // TODO: Navigate to edit league
                      Get.snackbar('Edit League', 'Edit functionality coming soon!');
                    },
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit League'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      // TODO: Navigate to league settings
                      Get.snackbar('League Settings', 'Settings functionality coming soon!');
                    },
                    icon: const Icon(Icons.settings),
                    label: const Text('Settings'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _showDeleteConfirmation() {
    Get.dialog(
      AlertDialog(
        title: const Text('Delete League'),
        content: const Text(
          'Are you sure you want to delete this league? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _leagueController.deleteCurrentLeague();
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
