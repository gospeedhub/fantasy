import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: _buildAppBar(),
      body: TabBarView(
        controller: _tabController,
        children: [
          PremierLeagueStandingsTab(),
          const FantasyLeagueRankingsTab(),
        ],
      ),
      bottomNavigationBar: const MainBottomNav(currentIndex: 0),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text(
        'Leaderboards',
        style: GoogleFonts.poppins(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      backgroundColor: AppTheme.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      bottom: TabBar(
        controller: _tabController,
        indicatorColor: Colors.white,
        indicatorWeight: 3,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        labelStyle: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        tabs: const [
          Tab(
            icon: Icon(Icons.sports_soccer, size: 20),
            text: 'Premier League',
          ),
          Tab(
            icon: Icon(Icons.emoji_events, size: 20),
            text: 'Fantasy League',
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed: _refreshCurrentTab,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
    );
  }
}
