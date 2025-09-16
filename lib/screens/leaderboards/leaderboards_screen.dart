import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../controllers/auto_refresh_controller.dart';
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
    _initializeAutoRefresh();
  }
  
  void _initializeAutoRefresh() {
    try {
      Get.put(AutoRefreshController(), permanent: true);
      debugPrint('✅ LeaderboardsScreen: AutoRefreshController initialized');
    } catch (e) {
      debugPrint('❌ LeaderboardsScreen: Failed to initialize AutoRefreshController: $e');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
                const FantasyLeagueRankingsTab(),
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
    );
  }
}
