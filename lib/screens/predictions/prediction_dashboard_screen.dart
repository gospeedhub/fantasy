import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import 'season_winner_prediction_screen.dart';
import 'weekly_match_prediction_screen.dart';

class PredictionDashboardScreen extends StatefulWidget {
  final String leagueId;
  final String leagueName;

  const PredictionDashboardScreen({
    Key? key,
    required this.leagueId,
    required this.leagueName,
  }) : super(key: key);

  @override
  State<PredictionDashboardScreen> createState() => _PredictionDashboardScreenState();
}

class _PredictionDashboardScreenState extends State<PredictionDashboardScreen> {
  final PredictionController _predictionController = Get.find<PredictionController>();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _predictionController.getSeasonWinnerPrediction(widget.leagueId),
      _predictionController.getWeeklyMatchPredictionsByLeague(widget.leagueId),
      _predictionController.getUpcomingMatchesForPrediction(widget.leagueId),
      _predictionController.getPredictionStats(widget.leagueId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Predictions - ${widget.leagueName}'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Obx(() {
        if (_predictionController.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats Overview
              _buildStatsOverview(),
              const SizedBox(height: 24),
              
              // Season Winner Prediction
              _buildSeasonPredictionSection(),
              const SizedBox(height: 24),
              
              // Weekly Predictions
              _buildWeeklyPredictionsSection(),
            ],
          ),
        );
      }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPredictionOptions(),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Make Prediction'),
      ),
    );
  }

  Widget _buildStatsOverview() {
    final stats = _predictionController.predictionStats.value;
    if (stats == null) return const SizedBox.shrink();

    return Row(
      children: [
        Expanded(
          child: _buildStatCard('Total Points', '${stats.totalPointsEarned}', Icons.stars, Colors.amber),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard('Accuracy', '${stats.accuracyPercentage.toStringAsFixed(1)}%', Icons.track_changes, Colors.green),
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color),
          ),
          Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildSeasonPredictionSection() {
    final seasonPrediction = _predictionController.currentSeasonPrediction.value;
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events, color: Colors.blue),
              const SizedBox(width: 8),
              const Text(
                'Season Winner Prediction',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue),
              ),
              const Spacer(),
              if (seasonPrediction == null)
                TextButton(
                  onPressed: () => _navigateToSeasonPrediction(),
                  child: const Text('Make Prediction'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (seasonPrediction != null) ...[
            Text(
              seasonPrediction.predictedTeamName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              seasonPrediction.reason,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ] else ...[
            const Text('No season winner prediction made yet.', style: TextStyle(color: Colors.grey)),
          ],
        ],
      ),
    );
  }

  Widget _buildWeeklyPredictionsSection() {
    final weeklyPredictions = _predictionController.weeklyPredictions;
    final unpredictedMatches = _predictionController.getUnpredictedUpcomingMatches();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_soccer, color: Colors.orange),
              const SizedBox(width: 8),
              const Text(
                'Weekly Match Predictions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orange),
              ),
              const Spacer(),
              Text(
                '${unpredictedMatches.length} available',
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (weeklyPredictions.isNotEmpty) ...[
            ...weeklyPredictions.take(3).map((prediction) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        prediction.homeTeamName,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        prediction.predictedScoreDisplay,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        prediction.awayTeamName,
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ] else ...[
            const Text('No match predictions yet.', style: TextStyle(color: Colors.grey)),
          ],
        ],
      ),
    );
  }

  void _showPredictionOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Make a Prediction', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _navigateToSeasonPrediction();
                },
                icon: const Icon(Icons.emoji_events),
                label: const Text('Season Winner Prediction'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _navigateToWeeklyPrediction();
                },
                icon: const Icon(Icons.sports_soccer),
                label: const Text('Weekly Match Prediction'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToSeasonPrediction() {
    Get.to(() => SeasonWinnerPredictionScreen(
      leagueId: widget.leagueId,
      leagueName: widget.leagueName,
    ));
  }

  void _navigateToWeeklyPrediction() {
    Get.to(() => WeeklyMatchPredictionScreen(
      leagueId: widget.leagueId,
      leagueName: widget.leagueName,
    ));
  }
}
