import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../models/premier_league_team_model.dart';
import '../../services/apifootbal_premier_league_service.dart';
import '../../services/api_football_config_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../controllers/team_controller.dart';
import '../fantasy_team/team_builder_screen.dart';
import '../../widgets/main_app_bar.dart';
import 'package:shimmer/shimmer.dart';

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
      // final dataSource = _dataSourceInfo['dataSource'] ?? 'Unknown';
      // ToastService.showSuccess('Loaded ${teams.length} teams from $dataSource.');
    } catch (e) {
      print(' EPLTeamSelection: Error loading teams: $e');
      setState(() {
        _isLoading = false;
      });
      ToastService.showError('Failed to load teams. Please try again.');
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
      Builder(
        builder: (context) => AlertDialog(
          title: Text(
            'Select ${team.name}?',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 18,
                tablet: 20,
                desktop: 22,
              ),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Image.network(
                  team.fullLogoUrl,
                  width: Responsive.isMobile(context)
                      ? 60
                      : Responsive.isTablet(context)
                      ? 60
                      : 70,
                  height: Responsive.isMobile(context)
                      ? 60
                      : Responsive.isTablet(context)
                      ? 60
                      : 70,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Shimmer.fromColors(
                      baseColor: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[800]!
                          : Colors.grey[300]!,
                      highlightColor:
                          Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[700]!
                          : Colors.grey[100]!,
                      child: Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: Responsive.isMobile(context)
                        ? 60
                        : Responsive.isTablet(context)
                        ? 60
                        : 70,
                    height: Responsive.isMobile(context)
                        ? 60
                        : Responsive.isTablet(context)
                        ? 60
                        : 70,
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[700]
                          : Colors.grey[300],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.sports_soccer,
                      size: Responsive.isMobile(context)
                          ? 40
                          : Responsive.isTablet(context)
                          ? 45
                          : 50,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey[400]
                          : Colors.grey,
                    ),
                  ),
                ),
              ),
              SizedBox(height: Responsive.responsiveSpacing(context) * 2),
              Text(
                'You will draft players from ${team.name} only.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Builder(
              builder: (context) => TextButton(
                onPressed: () => Get.back(),
                child: Text(
                  'Cancel',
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
            ),
            Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Get.back();
                  _navigateToTeamDraft(team);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.responsiveSpacing(context) * 2,
                    vertical: Responsive.responsiveSpacing(context) * 1.5,
                  ),
                ),
                child: Text(
                  'Continue',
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
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToTeamDraft(PremierLeagueTeam team) {
    Get.to(
      () => TeamBuilderScreen(
        selectedTeamId: team.id,
        selectedTeamName: team.name,
        managerName: team.manager,
        bottomNavIndex: 0, // Keep home index when coming from home screen
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(title: 'Select EPL Team'),
      body: Column(
        children: [
          // Search Bar - Always show
          Container(
            padding: Responsive.responsivePadding(context),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.maxContentWidth(context),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search teams...',
                    hintStyle: TextStyle(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: Responsive.responsiveIconSize(context),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surface,
                    contentPadding: Responsive.responsivePadding(context),
                  ),
                ),
              ),
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? _buildSkeletonGrid()
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxContentWidth = Responsive.maxContentWidth(
                          context,
                        );
                        final horizontalPadding =
                            (constraints.maxWidth - maxContentWidth) > 0
                            ? (constraints.maxWidth - maxContentWidth) / 2
                            : 0.0;

                        final effectivePadding = EdgeInsets.symmetric(
                          horizontal:
                              horizontalPadding +
                              Responsive.responsiveSpacing(context),
                          vertical: Responsive.responsiveSpacing(context),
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
                            childAspectRatio: Responsive.isMobile(context)
                                ? 0.8
                                : Responsive.isTablet(context)
                                ? 0.75 // More height for 3 columns to fit content
                                : 0.85,
                            crossAxisSpacing:
                                Responsive.responsiveSpacing(context) * 2,
                            mainAxisSpacing:
                                Responsive.responsiveSpacing(context) * 2,
                          ),
                          itemCount: _filteredTeams.length,
                          itemBuilder: (context, index) {
                            final team = _filteredTeams[index];
                            return _buildTeamCard(team);
                          },
                        );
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
            Builder(
              builder: (context) => Container(
                width: Responsive.isMobile(context)
                    ? 60
                    : Responsive.isTablet(context)
                    ? 60
                    : 70,
                height: Responsive.isMobile(context)
                    ? 60
                    : Responsive.isTablet(context)
                    ? 60
                    : 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    width: Responsive.isMobile(context)
                        ? 60
                        : Responsive.isTablet(context)
                        ? 60
                        : 70,
                    height: Responsive.isMobile(context)
                        ? 60
                        : Responsive.isTablet(context)
                        ? 60
                        : 70,
                    team.fullLogoUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Shimmer.fromColors(
                        baseColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[800]!
                            : Colors.grey[300]!,
                        highlightColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]!
                            : Colors.grey[100]!,
                        child: Container(
                          width: double.infinity,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) => Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[700]
                            : Colors.grey[300],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.sports_soccer,
                        size: Responsive.isMobile(context)
                            ? 40
                            : Responsive.isTablet(context)
                            ? 45
                            : 50,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[400]
                            : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
            // Team Name
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.responsiveSpacing(context),
              ),
              child: Text(
                team.name,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(height: Responsive.responsiveSpacing(context)),
            // Team Info
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.responsiveSpacing(context),
                vertical: Responsive.responsiveSpacing(context) * 0.5,
              ),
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
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxContentWidth = Responsive.maxContentWidth(context);
        final horizontalPadding = (constraints.maxWidth - maxContentWidth) > 0
            ? (constraints.maxWidth - maxContentWidth) / 2
            : 0.0;

        final effectivePadding = EdgeInsets.symmetric(
          horizontal: horizontalPadding + Responsive.responsiveSpacing(context),
          vertical: Responsive.responsiveSpacing(context),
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
            childAspectRatio: Responsive.isMobile(context)
                ? 0.8
                : Responsive.isTablet(context)
                ? 0.75
                : 0.85,
            crossAxisSpacing: Responsive.responsiveSpacing(context) * 2,
            mainAxisSpacing: Responsive.responsiveSpacing(context) * 2,
          ),
          itemCount: 6, // Show 6 skeleton cards
          itemBuilder: (context, index) => _buildSkeletonCard(),
        );
      },
    );
  }

  Widget _buildSkeletonCard() {
    return Container(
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
          // Skeleton Logo
          _buildShimmerBlock(
            width: Responsive.isMobile(context)
                ? 60
                : Responsive.isTablet(context)
                ? 60
                : 70,
            height: Responsive.isMobile(context)
                ? 60
                : Responsive.isTablet(context)
                ? 60
                : 70,
            borderRadius: 12,
          ),
          SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
          // Skeleton Name
          _buildShimmerBlock(width: 100, height: 16, borderRadius: 4),
          SizedBox(height: Responsive.responsiveSpacing(context)),
          // Skeleton Info Tag
          _buildShimmerBlock(width: 120, height: 24, borderRadius: 8),
        ],
      ),
    );
  }

  Widget _buildShimmerBlock({
    required double width,
    required double height,
    required double borderRadius,
  }) {
    return Shimmer.fromColors(
      baseColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[800]!
          : Colors.grey[300]!,
      highlightColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[700]!
          : Colors.grey[100]!,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}
