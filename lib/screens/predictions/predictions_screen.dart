import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../controllers/prediction_controller.dart';
import '../../widgets/main_app_bar.dart';
import 'weekly_match_prediction_screen.dart';
import 'season_winner_prediction_screen.dart';

class PredictionsScreen extends StatefulWidget {
  final int initialIndex;
  const PredictionsScreen({Key? key, this.initialIndex = 0}) : super(key: key);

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
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialIndex,
    );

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
      appBar: const MainAppBar(title: 'Predictions'),
      body: Column(
        children: [
          // Custom TabBar with white background (constrained to responsive width)
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(context),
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
                            tablet: 17,
                            desktop: 18,
                          ),
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorWeight: 3,
                      tabs: const [
                        Tab(icon: Icon(Icons.sports_soccer), text: 'Weekly'),
                        Tab(
                          icon: Icon(Icons.emoji_events),
                          text: 'Season Winner',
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
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.maxContentWidth(context),
                ),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    WeeklyMatchPredictionScreen(
                      key: const PageStorageKey<String>(
                        'weekly_predictions_tab',
                      ),
                      showAppBar: false,
                    ),
                    SeasonWinnerPredictionScreen(
                      key: const PageStorageKey<String>('season_winner_tab'),
                      showAppBar: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
