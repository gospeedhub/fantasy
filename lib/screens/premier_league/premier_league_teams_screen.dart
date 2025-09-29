import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_team_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../theme/theme.dart';

import '../../routes/app_router.dart';

class PremierLeagueTeamsScreen extends StatefulWidget {
  const PremierLeagueTeamsScreen({super.key});

  @override
  State<PremierLeagueTeamsScreen> createState() =>
      _PremierLeagueTeamsScreenState();
}

class _PremierLeagueTeamsScreenState extends State<PremierLeagueTeamsScreen>
    with TickerProviderStateMixin {
  final EnhancedPremierLeagueService _service = EnhancedPremierLeagueService();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  List<PremierLeagueTeam> _teams = [];
  List<PremierLeagueTeam> _filteredTeams = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _filterCity = 'All';
  List<String> _cities = [];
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
    _initializeService();
  }

  Future<void> _initializeService() async {
    try {
      // Initialize API-Football configuration
      await ApiFootballConfigService.initialize();

      // Initialize enhanced service
      await EnhancedPremierLeagueService.initialize();

      // Get data source info
      _dataSourceInfo = ApiFootballConfigService.getConfigInfo();

      // Load teams
      await _loadTeams();
    } catch (e) {
      print(
        '[ERROR] PremierLeagueTeamsScreen: Failed to initialize service: $e',
      );
      Get.snackbar(
        'Error',
        'Failed to initialize data service',
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadTeams() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final teams = await _service.getAllTeams();
      setState(() {
        _teams = teams;
        _filteredTeams = teams;
        _cities = ['All', ...teams.map((t) => t.city).toSet().toList()..sort()];
        _isLoading = false;
      });
      _animationController.forward();

      // Show data source info
      final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      Get.snackbar(
        'Teams Loaded',
        'Loaded ${teams.length} teams from $dataSource',
        backgroundColor: Colors.green,
        colorText: Theme.of(context).colorScheme.surface,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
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

  void _filterTeams() {
    setState(() {
      _filteredTeams = _teams.where((team) {
        final matchesSearch =
            team.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            team.city.toLowerCase().contains(_searchQuery.toLowerCase());
        final matchesCity = _filterCity == 'All' || team.city == _filterCity;
        return matchesSearch && matchesCity;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Premier League Teams',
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
                _buildSearchAndFilter(),
                Expanded(child: _buildTeamsGrid()),
              ],
            ),
    );
  }

  Widget _buildSearchAndFilter() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Search bar
          TextField(
            onChanged: (value) {
              _searchQuery = value;
              _filterTeams();
            },
            decoration: InputDecoration(
              hintText: 'Search teams...',
              hintStyle: GoogleFonts.poppins(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[500],
              ),
              prefixIcon: const Icon(
                Icons.search,
                color: AppTheme.primaryColor,
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 16),
          // City filter
          DropdownButtonFormField<String>(
            value: _filterCity,
            decoration: InputDecoration(
              labelText: 'Filter by City',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
            ),
            items: _cities.map((city) {
              return DropdownMenuItem(
                value: city,
                child: Text(
                  city == 'All' ? 'All Cities' : city,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _filterCity = value!;
                _filterTeams();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsGrid() {
    if (_filteredTeams.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey[500]
                  : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No teams found',
              style: GoogleFonts.poppins(
                fontSize: 18,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              style: GoogleFonts.poppins(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[400]
                    : Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width > 600 ? 3 : 2,
          childAspectRatio:
              0.8, // Increased from 0.75 to 0.8 to give more height
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _filteredTeams.length,
        itemBuilder: (context, index) {
          final team = _filteredTeams[index];
          return _TeamCard(
            team: team,
            onTap: () {
              print('TeamCard: Tapping team: ${team.name}');
              print('TeamCard: Team data: $team');
              Get.toNamed(AppRoutes.teamDetails, arguments: team);
            },
          );
        },
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  final PremierLeagueTeam team;
  final VoidCallback onTap;

  const _TeamCard({required this.team, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[800]?.withValues(alpha: 0.3)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            // Team header with gradient background
            Container(
              height: 65, // Reduced from 80 to 65 to save 15px
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(
                      int.parse('0xFF${team.primaryColor.replaceAll('#', '')}'),
                    ),
                    Color(
                      int.parse(
                        '0xFF${team.secondaryColor.replaceAll('#', '')}',
                      ),
                    ),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Stack(
                children: [
                  // Position badge
                  Positioned(
                    top: 8, // Reduced from 12 to 8
                    right: 8, // Reduced from 12 to 8
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ), // Reduced from 8,4 to 6,3
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(
                          8,
                        ), // Reduced from 12 to 8
                      ),
                      child: Text(
                        '#${team.leaguePosition}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 10, // Reduced from 12 to 10
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  // Team logo
                  Center(
                    child: Container(
                      width: 40, // Reduced from 50 to 40
                      height: 40, // Reduced from 50 to 40
                      child: Image.network(
                        team.fullLogoUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              Icons.sports_soccer,
                              size: 20, // Reduced from 24 to 20
                              color: Color(
                                int.parse(
                                  '0xFF${team.primaryColor.replaceAll('#', '')}',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Team info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(6), // Reduced from 8 to 6
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Team name
                    Text(
                      team.shortName,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 15, // Reduced from 16 to 15
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 0), // Reduced from 1 to 0
                    // Full team name
                    Text(
                      team.name,
                      style: GoogleFonts.poppins(
                        fontSize: 10, // Reduced from 11 to 10
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[400]
                            : Colors.grey[600],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2), // Reduced from 4 to 2
                    // City
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 10, // Reduced from 12 to 10
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[400]
                              : Colors.grey[500],
                        ),
                        const SizedBox(width: 1), // Reduced from 2 to 1
                        Expanded(
                          child: Text(
                            team.city,
                            style: GoogleFonts.poppins(
                              fontSize: 9, // Reduced from 10 to 9
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[500],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2), // Reduced from 4 to 2
                    // Stats row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _StatItem(
                          label: 'P',
                          value: '${team.points}',
                          color: Colors.blue,
                        ),
                        _StatItem(
                          label: 'W',
                          value: '${team.wins}',
                          color: Colors.green,
                        ),
                        _StatItem(
                          label: 'D',
                          value: '${team.draws}',
                          color: Colors.orange,
                        ),
                        _StatItem(
                          label: 'L',
                          value: '${team.losses}',
                          color: Colors.red,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2), // Reduced from 4 to 2
                    // Goal difference
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ), // Reduced from 6,2 to 4,1
                      decoration: BoxDecoration(
                        color: team.goalDifference >= 0
                            ? (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.green[50])
                            : (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.red.withValues(alpha: 0.2)
                                  : Colors.red[50]),
                        borderRadius: BorderRadius.circular(
                          4,
                        ), // Reduced from 6 to 4
                        border: Border.all(
                          color: team.goalDifference >= 0
                              ? Colors.green
                              : Colors.red,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'GD: ${team.goalDifference >= 0 ? '+' : ''}${team.goalDifference}',
                        style: GoogleFonts.poppins(
                          fontSize: 8, // Reduced from 9 to 8
                          fontWeight: FontWeight.bold,
                          color: team.goalDifference >= 0
                              ? Colors.green[700]
                              : Colors.red[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 8, // Reduced from 9 to 8
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[400]
                : Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 0), // Reduced from 1 to 0
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 10, // Reduced from 11 to 10
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
