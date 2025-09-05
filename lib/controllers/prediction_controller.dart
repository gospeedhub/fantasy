import 'package:get/get.dart';
import '../models/prediction_model.dart';
import '../services/prediction_service.dart';

class PredictionController extends GetxController {
  final PredictionService _predictionService = PredictionService();

  // Observable variables
  final RxBool isLoading = false.obs;
  final RxBool isCreatingPrediction = false.obs;
  
  // Season Winner Predictions
  final Rx<SeasonWinnerPrediction?> currentSeasonPrediction = Rx<SeasonWinnerPrediction?>(null);
  final RxList<SeasonWinnerPrediction> seasonPredictions = <SeasonWinnerPrediction>[].obs;
  
  // Weekly Match Predictions
  final RxList<WeeklyMatchPrediction> weeklyPredictions = <WeeklyMatchPrediction>[].obs;
  final RxList<Map<String, dynamic>> upcomingMatches = <Map<String, dynamic>>[].obs;
  
  // Prediction Stats
  final Rx<PredictionStats?> predictionStats = Rx<PredictionStats?>(null);
  final RxList<PredictionStats> predictionLeaderboard = <PredictionStats>[].obs;

  // Error handling
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    clearError();
  }

  void clearError() {
    errorMessage.value = '';
  }

  // Season Winner Prediction Methods

  /// Create a season winner prediction
  Future<bool> createSeasonWinnerPrediction({
    required String leagueId,
    required String predictedTeamId,
    required String predictedTeamName,
    required String reason,
  }) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      final prediction = await _predictionService.createSeasonWinnerPrediction(
        leagueId: leagueId,
        teamId: predictedTeamId,
        reason: reason,
      );

      currentSeasonPrediction.value = prediction;
      
      // Update the list if it exists
      final existingIndex = seasonPredictions.indexWhere((p) => p.id == prediction.id);
      if (existingIndex >= 0) {
        seasonPredictions[existingIndex] = prediction;
      } else {
        seasonPredictions.add(prediction);
      }

      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Get user's season winner prediction for a league
  Future<void> getSeasonWinnerPrediction(String leagueId) async {
    try {
      isLoading.value = true;
      clearError();

      final prediction = await _predictionService.getSeasonWinnerPrediction(leagueId);
      currentSeasonPrediction.value = prediction;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Get all season winner predictions for a league
  Future<void> getSeasonWinnerPredictionsByLeague(String leagueId) async {
    try {
      isLoading.value = true;
      clearError();

      final predictions = await _predictionService.getSeasonWinnerPredictionsByLeague(leagueId);
      seasonPredictions.assignAll(predictions);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  // Weekly Match Prediction Methods

  /// Create a weekly match prediction
  Future<bool> createWeeklyMatchPrediction({
    required String leagueId,
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required String reason,
    required DateTime matchKickoff,
  }) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      final prediction = await _predictionService.createWeeklyMatchPrediction(
        leagueId: leagueId,
        matchId: matchId,
        predictedWinner: predictedResult,
        reason: reason,
      );

      // Update the list
      final existingIndex = weeklyPredictions.indexWhere((p) => p.id == prediction.id);
      if (existingIndex >= 0) {
        weeklyPredictions[existingIndex] = prediction;
      } else {
        weeklyPredictions.add(prediction);
      }

      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Get user's weekly match prediction for a specific match
  Future<WeeklyMatchPrediction?> getWeeklyMatchPrediction(String matchId) async {
    try {
      clearError();

      final prediction = await _predictionService.getWeeklyMatchPrediction(matchId);
      
      // Update the list if prediction exists
      if (prediction != null) {
        final existingIndex = weeklyPredictions.indexWhere((p) => p.id == prediction.id);
        if (existingIndex >= 0) {
          weeklyPredictions[existingIndex] = prediction;
        } else {
          weeklyPredictions.add(prediction);
        }
      }

      return prediction;
    } catch (e) {
      errorMessage.value = e.toString();
      return null;
    }
  }

  /// Get all weekly match predictions for a league
  Future<void> getWeeklyMatchPredictionsByLeague(String leagueId, {int? gameweek}) async {
    try {
      isLoading.value = true;
      clearError();

      final predictions = await _predictionService.getLeagueWeeklyMatchPredictions(leagueId);
      weeklyPredictions.assignAll(predictions);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Get upcoming matches for prediction
  Future<void> getUpcomingMatchesForPrediction(String leagueId, {int limit = 10}) async {
    try {
      isLoading.value = true;
      clearError();

      final matches = await _predictionService.getUpcomingMatchesForPrediction(leagueId);
      upcomingMatches.assignAll(matches);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  // Prediction Stats Methods

  /// Get user's prediction stats for a league
  Future<void> getPredictionStats(String leagueId) async {
    try {
      isLoading.value = true;
      clearError();

      final stats = await _predictionService.getPredictionStats(leagueId);
      predictionStats.value = stats;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Get league prediction leaderboard
  Future<void> getLeaguePredictionLeaderboard(String leagueId) async {
    try {
      isLoading.value = true;
      clearError();

      final leaderboard = await _predictionService.getLeaguePredictionLeaderboard(leagueId);
      predictionLeaderboard.assignAll(leaderboard);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  // Helper Methods

  /// Check if user has already predicted for a specific match
  bool hasPredictedForMatch(String matchId) {
    return weeklyPredictions.any((prediction) => prediction.matchId == matchId);
  }

  /// Get user's prediction for a specific match
  WeeklyMatchPrediction? getPredictionForMatch(String matchId) {
    try {
      return weeklyPredictions.firstWhere((prediction) => prediction.matchId == matchId);
    } catch (e) {
      return null;
    }
  }

  /// Get predictions for a specific gameweek
  List<WeeklyMatchPrediction> getPredictionsForGameweek(int gameweek) {
    // This would need to be implemented based on how gameweek is stored
    // For now, returning all predictions
    return weeklyPredictions.toList();
  }

  /// Get upcoming matches that user hasn't predicted yet
  List<Map<String, dynamic>> getUnpredictedUpcomingMatches() {
    return upcomingMatches.where((match) {
      final matchId = match['matchId'] as String;
      return !hasPredictedForMatch(matchId);
    }).toList();
  }


  /// Refresh all data for a league
  Future<void> refreshLeagueData(String leagueId) async {
    await Future.wait([
      getSeasonWinnerPrediction(leagueId),
      getWeeklyMatchPredictionsByLeague(leagueId),
      getUpcomingMatchesForPrediction(leagueId),
      getPredictionStats(leagueId),
      getLeaguePredictionLeaderboard(leagueId),
    ]);
  }

  /// Clear all prediction data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('🧹 PredictionController: Clearing all prediction data...');
      
      // Clear all reactive variables
      isLoading.value = false;
      isCreatingPrediction.value = false;
      currentSeasonPrediction.value = null;
      seasonPredictions.clear();
      weeklyPredictions.clear();
      upcomingMatches.clear();
      predictionStats.value = null;
      predictionLeaderboard.clear();
      errorMessage.value = '';
      
      print('✅ PredictionController: All prediction data cleared');
    } catch (e) {
      print('❌ PredictionController: Error clearing data: $e');
    }
  }
}
