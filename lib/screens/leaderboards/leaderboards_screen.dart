import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../controllers/league_table_controller.dart';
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

  void _refreshCurrentTab() {
    if (_tabController.index == 0) {
      // Refresh Premier League table
      if (Get.isRegistered<LeagueTableController>()) {
        final controller = Get.find<LeagueTableController>();
        controller.refreshLeagueTable();

        // Show a brief snackbar to indicate refresh
        Get.snackbar(
          'Refreshing',
          'Premier League table is being updated...',
          duration: const Duration(seconds: 1),
          backgroundColor: AppTheme.primaryColor,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
        );
      }
    } else {
      // Refresh Fantasy League rankings
      setState(() {});

      // Show a brief snackbar to indicate refresh
      Get.snackbar(
        'Refreshing',
        'Fantasy League rankings are being updated...',
        duration: const Duration(seconds: 1),
        backgroundColor: AppTheme.primaryColor,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  void _openSearchModal() {
    // This method is only called when search icon is visible (Fantasy Rankings tab)
    _showSearchModalCallback?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // Custom TabBar with white background
          Container(
            color: Colors.white,
            child: Theme(
              data: Theme.of(context).copyWith(
                tabBarTheme: TabBarThemeData(
                  indicatorColor: AppTheme.primaryColor,
                  labelColor: AppTheme.primaryColor,
                  unselectedLabelColor: Colors.grey[600],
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
          color: Colors.white,
        ),
      ),
      backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        // Only show search icon when on Fantasy Rankings tab
        if (_tabController.index == 1)
          IconButton(
            onPressed: _openSearchModal,
            icon: const Icon(Icons.search, color: Colors.white),
            tooltip: 'Search Rankings',
          ),
        // IconButton(
        //   onPressed: _refreshCurrentTab,
        //   icon: const Icon(Icons.refresh, color: Colors.white),
        //   tooltip: 'Refresh',
        // ),
      ],
    );
  }
}
