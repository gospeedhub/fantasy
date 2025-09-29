import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_team_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';
import '../../controllers/team_controller.dart';
import '../fantasy_team/team_builder_screen.dart';

class EPLTeamSelectionScreen extends StatefulWidget {
  const EPLTeamSelectionScreen({super.key});

  @override
  State<EPLTeamSelectionScreen> createState() => _EPLTeamSelectionScreenState();
}

class _EPLTeamSelectionScreenState extends State<EPLTeamSelectionScreen>
    with TickerProviderStateMixin {
  final EnhancedPremierLeagueService _service = EnhancedPremierLeagueService();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  List<PremierLeagueTeam> _teams = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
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
    _loadTeams();
    _clearPreviousTeamState();
  }

  /// Clear any previous team state when returning to team selection
  Future<void> _clearPreviousTeamState() async {
    try {
      final teamController = Get.find<TeamController>();
      // Only clear if user has a draft team (meaning they were building a team)
      if (teamController.hasDraftTeam.value) {
        debugPrint(
          '[REFRESHING] EPLTeamSelection: User returned to team selection, clearing previous team state',
        );
        await teamController.clearDraftTeam();
        teamController.clearTeamForNewSelection();
        debugPrint(' EPLTeamSelection: Previous team state cleared');
      }
    } catch (e) {
      debugPrint(' EPLTeamSelection: Error clearing previous team state: $e');
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTeams() async {
    try {
      print('[REFRESHING] EPLTeamSelection: Starting to load teams...');

      // Initialize API-Football configuration
      await ApiFootballConfigService.initialize();
      print(' EPLTeamSelection: ApiFootballConfigService initialized');

      // Initialize enhanced service
      await EnhancedPremierLeagueService.initialize();
      print(' EPLTeamSelection: EnhancedPremierLeagueService initialized');

      // Get data source info
      _dataSourceInfo = ApiFootballConfigService.getConfigInfo();
      print('[STATUS] EPLTeamSelection: Data source info: $_dataSourceInfo');

      print('[REFRESHING] EPLTeamSelection: Calling _service.getAllTeams()...');
      final teams = await _service.getAllTeams();
      print(' EPLTeamSelection: Got ${teams.length} teams');

      setState(() {
        _teams = teams;
        _isLoading = false;
      });
      _animationController.forward();

      // Show data source info
      final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      Get.snackbar(
        'Teams Loaded',
        'Loaded ${teams.length} teams from $dataSource',
        backgroundColor: Theme.of(context).colorScheme.primary,
        colorText: Theme.of(context).colorScheme.onPrimary,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      print(' EPLTeamSelection: Error loading teams: $e');
      setState(() {
        _isLoading = false;
      });
      Get.snackbar(
        'Error',
        'Failed to load teams: $e',
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
    }
  }

  List<PremierLeagueTeam> get _filteredTeams {
    if (_searchQuery.isEmpty) return _teams;
    return _teams
        .where(
          (team) =>
              team.name.toLowerCase().contains(_searchQuery.toLowerCase()),
        )
        .toList();
  }

  void _selectTeam(PremierLeagueTeam team) {
    Get.dialog(
      AlertDialog(
        title: Text('Select ${team.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.network(
              team.fullLogoUrl,
              width: 80,
              height: 80,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[700]
                      : Colors.grey[300],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.sports_soccer,
                  size: 40,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[400]
                      : Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You will draft players from ${team.name} only.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _navigateToTeamDraft(team);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  void _navigateToTeamDraft(PremierLeagueTeam team) {
    Get.to(
      () => TeamBuilderScreen(
        selectedTeamId: team.id,
        selectedTeamName: team.name,
        bottomNavIndex: 0, // Keep home index when coming from home screen
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Choose Your EPL Team',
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
          : Column(
              children: [
                // Search Bar
                Container(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search teams...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                    ),
                  ),
                ),
                // Teams Grid
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.8,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                      itemCount: _filteredTeams.length,
                      itemBuilder: (context, index) {
                        final team = _filteredTeams[index];
                        return _buildTeamCard(team);
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTeamCard(PremierLeagueTeam team) {
    return GestureDetector(
      onTap: () => _selectTeam(team),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Team Logo
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.shadow.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  team.fullLogoUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[700]
                          : Colors.grey[300],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.sports_soccer,
                      size: 40,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[400]
                          : Colors.grey,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Team Name
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                team.name,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            // Team Info
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.accentColor.withOpacity(0.2)
                    : AppTheme.accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Premier League',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.accentColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
