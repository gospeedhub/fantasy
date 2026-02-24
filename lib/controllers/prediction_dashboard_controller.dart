import 'package:get/get.dart';
import '../models/prediction_model.dart';
import '../services/prediction_dashboard_service.dart';

class PredictionDashboardController extends GetxController {
  final PredictionDashboardService _dashboardService =
      PredictionDashboardService();

  // Observable variables
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  // Season Winner Prediction
  final Rx<SeasonWinnerPrediction?> currentSeasonPrediction =
      Rx<SeasonWinnerPrediction?>(null);

  // Weekly Match Predictions (for performance overview)
  final RxList<WeeklyMatchPrediction> weeklyPredictions =
      <WeeklyMatchPrediction>[].obs;

  // Prediction Stats
  final Rx<PredictionStats?> predictionStats = Rx<PredictionStats?>(null);
  final RxString userRank = 'Pending'.obs;

  @override
  void onInit() {
    super.onInit();
    loadDashboardData();
  }

  /// Load performance data from Firestore (for dashboard overview)
  Future<void> loadDashboardData() async {
    try {
      isLoading.value = true;
      clearError();

      print('[PredictionDashboardController] Loading performance data...');

      // Check if user is authenticated
      if (!_dashboardService.isUserAuthenticated) {
        print('[PredictionDashboardController] No authenticated user found');
        errorMessage.value = 'User not authenticated';
        return;
      }

      // Load only performance-related data from Firestore
      final results = await Future.wait([
        _dashboardService.getSeasonWinnerPrediction(),
        _dashboardService.getWeeklyMatchPredictions(),
        _dashboardService.getPredictionStats(),
      ]);

      // Assign results
      currentSeasonPrediction.value = results[0] as SeasonWinnerPrediction?;
      weeklyPredictions.assignAll(results[1] as List<WeeklyMatchPrediction>);
      final stats = results[2] as PredictionStats;
      predictionStats.value = stats;
      userRank.value = stats.rank;

      print(
        '[PredictionDashboardController] Performance data loaded successfully',
      );
      print(
        '[PredictionDashboardController] - Season prediction: ${currentSeasonPrediction.value != null ? 'exists' : 'none'}',
      );
      print(
        '[PredictionDashboardController] - Weekly predictions: ${weeklyPredictions.length}',
      );
      print(
        '[PredictionDashboardController] - Stats: ${predictionStats.value != null ? 'loaded' : 'none'}',
      );
    } catch (e) {
      print(
        '[ERROR] PredictionDashboardController: Error loading performance data: $e',
      );
      errorMessage.value = 'Failed to load performance data: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Refresh dashboard data
  Future<void> refreshDashboardData() async {
    await loadDashboardData();
  }

  /// Get season winner prediction
  Future<void> getSeasonWinnerPrediction() async {
    try {
      isLoading.value = true;
      clearError();

      final prediction = await _dashboardService.getSeasonWinnerPrediction();
      currentSeasonPrediction.value = prediction;

      print(
        '[PredictionDashboardController] Season winner prediction loaded: ${prediction != null ? 'exists' : 'none'}',
      );
    } catch (e) {
      print(
        '[ERROR] PredictionDashboardController: Error loading season prediction: $e',
      );
      errorMessage.value = 'Failed to load season prediction: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Get weekly match predictions
  Future<void> getWeeklyMatchPredictions() async {
    try {
      isLoading.value = true;
      clearError();

      final predictions = await _dashboardService.getWeeklyMatchPredictions();
      weeklyPredictions.assignAll(predictions);

      print(
        '[PredictionDashboardController] Weekly predictions loaded: ${predictions.length}',
      );
    } catch (e) {
      print(
        '[ERROR] PredictionDashboardController: Error loading weekly predictions: $e',
      );
      errorMessage.value = 'Failed to load weekly predictions: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Get prediction stats
  Future<void> getPredictionStats() async {
    try {
      isLoading.value = true;
      clearError();

      final stats = await _dashboardService.getPredictionStats();
      predictionStats.value = stats;
      userRank.value = stats.rank;

      print(
        '[PredictionDashboardController] Prediction stats loaded: Rank ${stats.rank}',
      );
    } catch (e) {
      print(
        '[ERROR] PredictionDashboardController: Error loading prediction stats: $e',
      );
      errorMessage.value = 'Failed to load prediction stats: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Clear error message
  void clearError() {
    errorMessage.value = '';
  }

  double get accuracyPercentage {
    return predictionStats.value?.accuracyPercentage ?? 0.0;
  }

  /// Get total points earned
  int get totalPointsEarned {
    return predictionStats.value?.totalPointsEarned ?? 0;
  }

  /// Get total predictions count
  int get totalPredictionsCount {
    final stats = predictionStats.value;
    if (stats == null) return 0;
    return stats.totalSeasonPredictions + stats.totalWeeklyPredictions;
  }

  /// Get correct predictions count
  int get correctPredictionsCount {
    final stats = predictionStats.value;
    if (stats == null) return 0;
    return stats.correctSeasonPredictions + stats.correctWeeklyPredictions;
  }

  /// Clear all data (used when user logs out)
  void clearAllData() {
    try {
      print(
        '[INFO] PredictionDashboardController: Clearing all dashboard data...',
      );

      currentSeasonPrediction.value = null;
      weeklyPredictions.clear();
      predictionStats.value = null;
      clearError();

      print(
        '[SUCCESS] PredictionDashboardController: All dashboard data cleared',
      );
    } catch (e) {
      print(
        '[ERROR] PredictionDashboardController: Error clearing dashboard data: $e',
      );
    }
  }
}
