import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import 'fantasy_league_rankings_tab.dart';
import 'premier_league_standings_tab.dart';
import '../../widgets/main_app_bar.dart';
import '../../routes/app_router.dart';

class LeaderboardsScreen extends StatefulWidget {
  const LeaderboardsScreen({Key? key}) : super(key: key);

  @override
  State<LeaderboardsScreen> createState() => _LeaderboardsScreenState();
}

class _LeaderboardsScreenState extends State<LeaderboardsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  VoidCallback? _showSearchModalCallback;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _initializeAutoRefresh();
  }

  void _initializeAutoRefresh() {
    // Listen to tab changes to update app bar
    _tabController.addListener(() {
      setState(() {
        // This will trigger a rebuild of the app bar
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openSearchModal() {
    // This method is only called when search icon is visible (Fantasy Rankings tab)
    _showSearchModalCallback?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'Leaderboards',
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
        actions: [
          if (_tabController.index == 1)
            IconButton(
              onPressed: _openSearchModal,
              icon: const Icon(Icons.search),
              tooltip: 'Search Rankings',
            ),
        ],
      ),
      body: Column(
        children: [
          // Custom TabBar with white background (constrained to responsive width)
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: Responsive.isMobile(context) ? 16.0 : 24.0,
                  vertical: 4.0,
                ),
                child: Container(
                  color: Theme.of(context).colorScheme.surface,
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      tabBarTheme: TabBarThemeData(
                        indicatorColor: Theme.of(context).colorScheme.primary,
                        labelColor: Theme.of(context).colorScheme.primary,
                        unselectedLabelColor: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                        labelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 16,
                            tablet: 16,
                            desktop: 18,
                          ),
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 14,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorWeight: 3,
                      tabs: [
                        Builder(
                          builder: (context) => Tab(
                            icon: Icon(
                              Icons.sports_soccer,
                              size: Responsive.responsiveIconSize(context),
                            ),
                            text: 'Premier League',
                          ),
                        ),
                        Builder(
                          builder: (context) => Tab(
                            icon: Icon(
                              Icons.emoji_events,
                              size: Responsive.responsiveIconSize(context),
                            ),
                            text: 'Fantasy Rankings',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // TabBarView content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                PremierLeagueStandingsTab(),
                FantasyLeagueRankingsTab(
                  onSearchCallbackRegistered: (callback) {
                    _showSearchModalCallback = callback;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
