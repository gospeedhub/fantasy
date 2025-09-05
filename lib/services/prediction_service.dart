import '../services/api_service.dart';
import '../models/prediction_model.dart';

/// Unified PredictionService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class PredictionService {
  static final ApiService _apiService = ApiService();

  /// Create season winner prediction
  Future<SeasonWinnerPrediction> createSeasonWinnerPrediction({
    required String leagueId,
    required String teamId,
    String? reason,
  }) async {
    final data = await _apiService.createSeasonWinnerPrediction(
      leagueId: leagueId,
      teamId: teamId,
      reason: reason,
    );
    return SeasonWinnerPrediction.fromJson(data);
  }

  /// Get season winner prediction
  Future<SeasonWinnerPrediction?> getSeasonWinnerPrediction(String leagueId) async {
    final data = await _apiService.getSeasonWinnerPrediction(leagueId);
    return data != null ? SeasonWinnerPrediction.fromJson(data) : null;
  }

  /// Get league season winner predictions
  Future<List<SeasonWinnerPrediction>> getLeagueSeasonWinnerPredictions(String leagueId) async {
    final data = await _apiService.getLeagueSeasonWinnerPredictions(leagueId);
    return data.map((item) => SeasonWinnerPrediction.fromJson(item)).toList();
  }

  /// Create weekly match prediction
  Future<WeeklyMatchPrediction> createWeeklyMatchPrediction({
    required String leagueId,
    required String matchId,
    required String predictedWinner,
    String? reason,
  }) async {
    final data = await _apiService.createWeeklyMatchPrediction(
      leagueId: leagueId,
      matchId: matchId,
      predictedWinner: predictedWinner,
      reason: reason,
    );
    return WeeklyMatchPrediction.fromJson(data);
  }

  /// Get weekly match prediction
  Future<WeeklyMatchPrediction?> getWeeklyMatchPrediction(String matchId) async {
    final data = await _apiService.getWeeklyMatchPrediction(matchId);
    return data != null ? WeeklyMatchPrediction.fromJson(data) : null;
  }

  /// Get league weekly match predictions
  Future<List<WeeklyMatchPrediction>> getLeagueWeeklyMatchPredictions(String leagueId) async {
    final data = await _apiService.getLeagueWeeklyMatchPredictions(leagueId);
    return data.map((item) => WeeklyMatchPrediction.fromJson(item)).toList();
  }

  /// Get upcoming matches for predictions
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPredictions(String leagueId) async {
    return await _apiService.getUpcomingMatchesForPredictions(leagueId);
  }

  /// Get prediction statistics
  Future<PredictionStats?> getPredictionStats(String leagueId) async {
    final data = await _apiService.getPredictionStats(leagueId);
    return data != null ? PredictionStats.fromJson(data) : null;
  }

  /// Get prediction leaderboard
  Future<List<PredictionStats>> getPredictionLeaderboard(String leagueId) async {
    final data = await _apiService.getPredictionLeaderboard(leagueId);
    return data.map((item) => PredictionStats.fromJson(item)).toList();
  }

  /// Get season winner predictions by league (alias for getLeagueSeasonWinnerPredictions)
  Future<List<SeasonWinnerPrediction>> getSeasonWinnerPredictionsByLeague(String leagueId) async {
    return await getLeagueSeasonWinnerPredictions(leagueId);
  }

  /// Get upcoming matches for prediction (alias for getUpcomingMatchesForPredictions)
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPrediction(String leagueId) async {
    return await getUpcomingMatchesForPredictions(leagueId);
  }

  /// Get league prediction leaderboard (alias for getPredictionLeaderboard)
  Future<List<PredictionStats>> getLeaguePredictionLeaderboard(String leagueId) async {
    return await getPredictionLeaderboard(leagueId);
  }
}
