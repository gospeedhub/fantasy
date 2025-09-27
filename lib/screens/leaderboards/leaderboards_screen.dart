import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'fantasy_league_rankings_tab.dart';
import 'premier_league_standings_tab.dart';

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
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // Custom TabBar with white background
          Container(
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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorWeight: 3,
                tabs: const [
                  Tab(
                    icon: Icon(Icons.sports_soccer, size: 20),
                    text: 'Premier League',
                  ),
                  Tab(
                    icon: Icon(Icons.emoji_events, size: 20),
                    text: 'Fantasy Rankings',
                  ),
                ],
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

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text(
        'Leaderboards',
        style: GoogleFonts.poppins(
          fontSize: 23,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundColor: Theme.of(context).colorScheme.onPrimary,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onPrimary),
      actions: [
        // Only show search icon when on Fantasy Rankings tab
        if (_tabController.index == 1)
          IconButton(
            onPressed: _openSearchModal,
            icon: const Icon(Icons.search, color: Colors.white),
            tooltip: 'Search Rankings',
          ),
      ],
    );
  }
}
