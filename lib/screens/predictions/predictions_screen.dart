import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import 'weekly_match_prediction_screen.dart';
import 'season_winner_prediction_screen.dart';

class PredictionsScreen extends StatefulWidget {
  const PredictionsScreen({Key? key}) : super(key: key);

  @override
  State<PredictionsScreen> createState() => _PredictionsScreenState();
}

class _PredictionsScreenState extends State<PredictionsScreen>
    with SingleTickerProviderStateMixin {
  final PredictionController _predictionController =
      Get.find<PredictionController>();
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Defer initial loads to post-frame to avoid setState/markNeedsBuild during build.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await Future.wait([
          _predictionController.getUpcomingMatchesForPrediction(),
          _predictionController.getWeeklyMatchPredictionsByLeague(),
          _predictionController.getSeasonWinnerPrediction(),
          _predictionController.getPredictionStats(),
        ]);
      } catch (e) {
        debugPrint("[ERROR] PredictionsScreen init load error: $e");
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Predictions',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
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
                  Tab(icon: Icon(Icons.sports_soccer), text: 'Weekly'),
                  Tab(icon: Icon(Icons.emoji_events), text: 'Season Winner'),
                ],
              ),
            ),
          ),
          // TabBarView content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                WeeklyMatchPredictionScreen(showAppBar: false),
                SeasonWinnerPredictionScreen(showAppBar: false),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
