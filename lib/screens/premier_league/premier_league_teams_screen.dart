import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/premier_league_team_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../services/toast_service.dart';

import '../../utils/responsive.dart';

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
  bool _hasError = false;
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
      ToastService.showError(
        'Failed to initialize data service. Please try again.',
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
        _hasError = false;
      });

      final updatedTeams = await _service.getAllTeams();

      setState(() {
        _teams = updatedTeams
          ..sort((a, b) => a.leaguePosition.compareTo(b.leaguePosition));
        _filteredTeams = _teams;
        _cities = [
          'All',
          ...updatedTeams.map((t) => t.city).toSet().toList()..sort(),
        ];
        _isLoading = false;
        _hasError = false;
      });
      _animationController.forward();
    } catch (e) {
      print('[ERROR] PremierLeagueTeamsScreen: Failed to load teams: $e');
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      // ToastService.showError('Failed to load teams. Please try again.');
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
      appBar: const MainAppBar(
        title: 'Premier League Teams',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load teams',
                    style: GoogleFonts.poppins(fontSize: 18),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadTeams,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                _buildSearchAndFilter(),
                Expanded(child: _buildTeamsGrid()),
              ],
            ),
    );
  }

  Widget _buildSearchAndFilter() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Theme.of(
                  context,
                ).colorScheme.shadow.withOpacity(0.1),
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
                  prefixIcon: Icon(
                    Icons.search,
                    color: Theme.of(context).iconTheme.color,
                    size: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 22.0
                        : 24.0,
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 16.0
                        : Responsive.isTablet(context)
                        ? 20.0
                        : 24.0,
                    vertical: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                ),
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              // City filter
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(
                        context,
                      ).colorScheme.outline.withOpacity(0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(
                          context,
                        ).colorScheme.shadow.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, top: 2),
                        child: Text(
                          'Filter by City',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _filterCity,
                          isExpanded: false,
                          icon: Icon(
                            Icons.arrow_drop_down,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          items: _cities.map((city) {
                            return DropdownMenuItem(
                              value: city,
                              child: Text(
                                city == 'All' ? 'All Cities' : city,
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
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
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _filterCity = value!;
                              _filterTeams();
                            });
                          },
                          dropdownColor: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
              size: Responsive.isMobile(context)
                  ? 64.0
                  : Responsive.isTablet(context)
                  ? 72.0
                  : 80.0,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey[500]
                  : Colors.grey[400],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'No teams found',
              style: GoogleFonts.poppins(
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
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Text(
              'Try adjusting your search or filters',
              style: GoogleFonts.poppins(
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

    return FadeTransition(
      opacity: _fadeAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxContentWidth = Responsive.maxContentWidth(context);
          final horizontalPadding = (constraints.maxWidth - maxContentWidth) > 0
              ? (constraints.maxWidth - maxContentWidth) / 2
              : 0.0;

          final effectivePadding = EdgeInsets.symmetric(
            horizontal:
                horizontalPadding + Responsive.responsiveSpacing(context),
            vertical:
                Responsive.responsivePadding(context).vertical /
                2, // Use half vertical padding as base
          );

          return GridView.builder(
            padding: effectivePadding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: Responsive.gridCrossAxisCount(
                context,
                mobile: 2,
                tablet: 3,
                desktop: 3,
              ),
              mainAxisExtent: (Responsive.isMobile(context)
                      ? 260.0
                      : Responsive.isTablet(context)
                      ? 280.0
                      : 300.0) *
                  MediaQuery.of(context).textScaleFactor,
              crossAxisSpacing: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
              mainAxisSpacing: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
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
              ? Colors.grey[800]?.withOpacity(0.3)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            // Team header with gradient and background logo
            Container(
              height: 85 * MediaQuery.of(context).textScaleFactor,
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
                image: team.logoUrl.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(team.logoUrl),
                        fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                        colorFilter: ColorFilter.mode(
                          Colors.black.withOpacity(0.45),
                          BlendMode.dstATop,
                        ),
                      )
                    : null,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Stack(
                children: [
                  // Position badge - moved to left for balance
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surface.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '#${team.leaguePosition}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  // Short name prominently displayed in header area
                  Positioned(
                    bottom: 10,
                    left: 12,
                    child: Text(
                      team.shortName.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                        letterSpacing: 1.5,
                        color: Colors.white.withOpacity(0.9),
                        shadows: const [
                          Shadow(
                            blurRadius: 4.0,
                            color: Colors.black45,
                            offset: Offset(1.0, 1.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // team info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10), // Reduced from 12 to 10
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween, // Spread content
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // full Team name
                        Text(
                          team.name,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 16,
                              tablet: 20, // Reduced from 24
                              desktop: 22, // Reduced from 26
                            ),
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // short team name
                        Text(
                          team.shortName,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 10,
                              tablet: 14, // Reduced from 15
                              desktop: 15, // Reduced from 16
                            ),
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[800],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    // City
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: Responsive.isMobile(context)
                              ? 14.0 // Increased from 10 to 14
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 18.0,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[400]
                              : Colors.grey[800],
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            team.city,
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 12, // Increased from 9 to 12
                                tablet: 13,
                                desktop: 14,
                              ),
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[800],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    // Stats row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _StatItem(
                          label: 'Pts',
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
                    // Goal difference
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: team.goalDifference >= 0
                            ? (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.green.withOpacity(0.2)
                                  : Colors.green[50])
                            : (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.red.withOpacity(0.2)
                                  : Colors.red[50]),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: team.goalDifference >= 0
                              ? Colors.green
                              : Colors.red,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        'GD: ${team.goalDifference >= 0 ? '+' : ''}${team.goalDifference}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 10, // Increased from 8 to 12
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12, // Increased from 8 to 12
              tablet: 13,
              desktop: 14,
            ),
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[400]
                : Colors.grey[600],
            fontWeight: FontWeight.bold, // Made bold for prominence
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 16,
              tablet: 16, // Reduced from 18
              desktop: 18, // Reduced from 20
            ),
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
