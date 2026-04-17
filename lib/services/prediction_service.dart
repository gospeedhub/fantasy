import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../services/api_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../controllers/weekly_performance_controller.dart';
import '../models/prediction_model.dart';
import '../models/premier_league_team_model.dart';

/// Unified PredictionService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class PredictionService {
  static final ApiService _apiService = ApiService();

  /// Get Premier League teams
  Future<List<PremierLeagueTeam>> getPremierLeagueTeams() async {
    debugPrint(
      '[REFRESHING] PredictionService: Calling ApiService.getPremierLeagueTeams()...',
    );
    final result = await _apiService.getPremierLeagueTeams();
    debugPrint(
      '[SUCCESS] PredictionService: Received ${result.length} teams from ApiService',
    );
    return result;
  }

  /// Create season winner prediction
  Future<SeasonWinnerPrediction> createSeasonWinnerPrediction({
    required String teamId,
    required String teamName,
    int? predictedGoals,
    String? topScorer,
  }) async {
    final data = await _apiService.createSeasonWinnerPrediction(
      teamId: teamId,
      teamName: teamName,
      predictedGoals: predictedGoals,
      topScorer: topScorer,
    );
    return SeasonWinnerPrediction.fromJson(data);
  }

  /// Get season winner prediction
  Future<SeasonWinnerPrediction?> getSeasonWinnerPrediction() async {
    final data = await _apiService.getSeasonWinnerPrediction();
    if (data == null) return null;
    return SeasonWinnerPrediction.fromJson(data);
  }

  /// Get league season winner predictions
  Future<List<SeasonWinnerPrediction>> getLeagueSeasonWinnerPredictions(
    String leagueId,
  ) async {
    final data = await _apiService.getLeagueSeasonWinnerPredictions(leagueId);
    return data.map((item) => SeasonWinnerPrediction.fromJson(item)).toList();
  }

  /// Create weekly match prediction
  Future<WeeklyMatchPrediction> createWeeklyMatchPrediction({
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required DateTime matchKickoff,
  }) async {
    final data = await _apiService.createWeeklyMatchPrediction(
      matchId: matchId,
      homeTeamId: homeTeamId,
      homeTeamName: homeTeamName,
      awayTeamId: awayTeamId,
      awayTeamName: awayTeamName,
      predictedResult: predictedResult,
      predictedHomeScore: predictedHomeScore,
      predictedAwayScore: predictedAwayScore,
      matchKickoff: matchKickoff,
    );
    return WeeklyMatchPrediction.fromJson(data);
  }

  /// Create bulk weekly match predictions
  Future<Map<String, dynamic>> createBulkWeeklyPredictions({
    required List<Map<String, dynamic>> predictions,
  }) async {
    return await _apiService.createBulkWeeklyPredictions(
      predictions: predictions,
    );
  }

  /// Get weekly match prediction
  Future<WeeklyMatchPrediction?> getWeeklyMatchPrediction(
    String matchId,
  ) async {
    final data = await _apiService.getWeeklyMatchPrediction(matchId);
    return WeeklyMatchPrediction.fromJson(data);
  }

  /// Get league weekly match predictions
  Future<List<WeeklyMatchPrediction>> getLeagueWeeklyMatchPredictions() async {
    try {
      final data = await _apiService.getLeagueWeeklyMatchPredictions();
      return data.map((item) {
        try {
          return WeeklyMatchPrediction.fromJson(item);
        } catch (e) {
          print('[ERROR] Error parsing WeeklyMatchPrediction: $e');
          print('[ERROR] Problematic data: $item');
          rethrow;
        }
      }).toList();
    } catch (e) {
      print('[ERROR] Error in getLeagueWeeklyMatchPredictions: $e');
      rethrow;
    }
  }

  /// Get upcoming matches for predictions
  /// filterWithin24Hours: if true (default), only returns matches within 24 hours (for making predictions)
  ///                      if false, returns all upcoming matches (for banner countdown)
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPredictions({
    bool filterWithin24Hours = true,
  }) async {
    return await _apiService.getUpcomingMatchesForPredictions(
      filterWithin24Hours: filterWithin24Hours,
    );
  }

  /// Get prediction statistics
  Future<PredictionStats?> getPredictionStats() async {
    final data = await _apiService.getPredictionStats();
    return PredictionStats.fromJson(data);
  }

  /// Get prediction leaderboard
  Future<List<PredictionStats>> getPredictionLeaderboard() async {
    final data = await _apiService.getPredictionLeaderboard();
    return data.map((item) => PredictionStats.fromJson(item)).toList();
  }

  /// Get season winner predictions by league (alias for getLeagueSeasonWinnerPredictions)
  Future<List<SeasonWinnerPrediction>> getSeasonWinnerPredictionsByLeague(
    String leagueId,
  ) async {
    return await getLeagueSeasonWinnerPredictions(leagueId);
  }

  /// Get upcoming matches for prediction (alias for getUpcomingMatchesForPredictions)
  /// filterWithin24Hours: if true (default), only returns matches within 24 hours (for making predictions)
  ///                      if false, returns all upcoming matches (for banner countdown)
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPrediction({
    bool filterWithin24Hours = true,
  }) async {
    return await getUpcomingMatchesForPredictions(
      filterWithin24Hours: filterWithin24Hours,
    );
  }

  /// Get fixtures with prediction status
  Future<List<Map<String, dynamic>>> getFixturesWithPredictionStatus(
    String leagueId, {
    String? gameweek,
  }) async {
    // For now, return empty list - will be implemented when backend is ready
    return [];
  }

  /// Get live match updates
  Future<List<Map<String, dynamic>>> getLiveMatchUpdates() async {
    try {
      debugPrint('[REFRESHING] PredictionService: Getting live match updates');

      final liveMatches = await _apiService.getLiveMatchUpdates();

      debugPrint(
        '[SUCCESS] PredictionService: Retrieved ${liveMatches.length} live matches',
      );
      return liveMatches;
    } catch (e) {
      debugPrint('[ERROR] PredictionService: Error getting live matches: $e');
      return [];
    }
  }

  /// Get match results for a specific week
  Future<List<Map<String, dynamic>>> getMatchResults(int week) async {
    try {
      debugPrint('[REFRESHING] PredictionService: Getting match results for week $week');
      final results = await _apiService.getMatchResults(week);
      debugPrint('[SUCCESS] PredictionService: Retrieved ${results.length} results');
      return results;
    } catch (e) {
      debugPrint('[ERROR] PredictionService: Error getting results: $e');
      return [];
    }
  }

  /// Get current gameweek from GameweekFirestoreService
  Future<int> getCurrentGameweek() async {
    try {
      // Try GameweekFirestoreService first (most reliable)
      try {
        final gameweekService = Get.find<GameweekFirestoreService>();
        final firestoreGameweek = await gameweekService.loadCurrentGameweek();

        if (firestoreGameweek > 0) {
          print(
            '[SUCCESS] PredictionService: Current gameweek loaded from Firestore: $firestoreGameweek',
          );
          return firestoreGameweek;
        }
      } catch (e) {
        print(
          '[WARNING] PredictionService: GameweekFirestoreService failed: $e',
        );
      }

      // Fallback: Try WeeklyPerformanceController
      try {
        final weeklyController = Get.find<WeeklyPerformanceController>();
        if (weeklyController.currentGameweek.value > 0) {
          print(
            '[SUCCESS] PredictionService: Using gameweek from WeeklyPerformanceController: ${weeklyController.currentGameweek.value}',
          );
          return weeklyController.currentGameweek.value;
        }
      } catch (e) {
        print(
          '[WARNING] PredictionService: WeeklyPerformanceController not available: $e',
        );
      }

      // Ultimate fallback
      print('[WARNING] PredictionService: Using fallback gameweek: 7');
      return 7;
    } catch (error) {
      print(
        '[ERROR] PredictionService: Error getting current gameweek: $error',
      );
      return 7; // Default fallback
    }
  }

  /// Get maximum gameweek with results from GameweekFirestoreService
  Future<int> getMaxResultsWeek() async {
    try {
      final gameweekService = Get.find<GameweekFirestoreService>();
      return gameweekService.maxResultsWeek;
    } catch (e) {
      print('[ERROR] PredictionService: Error getting max results week: $e');
      return await getCurrentGameweek();
    }
  }

  /// Get next gameweek
  Future<int> getNextGameweek() async {
    // For now, return 2 - will be implemented when backend is ready
    return 2;
  }

  /// Get fixtures by gameweek
  Future<List<Map<String, dynamic>>> getFixturesByGameweek(int gameweek) async {
    // For now, return empty list - will be implemented when backend is ready
    return [];
  }

  /// Get league prediction leaderboard (alias for getPredictionLeaderboard)
  Future<List<PredictionStats>> getLeaguePredictionLeaderboard() async {
    return await getPredictionLeaderboard();
  }

  /// Create advanced prediction
  Future<WeeklyMatchPrediction> createAdvancedPrediction({
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required DateTime matchKickoff,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required Map<String, dynamic> advancedPredictions,
    required Map<String, int> confidence,
  }) async {
    final data = await _apiService.createAdvancedPrediction(
      matchId: matchId,
      homeTeamId: homeTeamId,
      homeTeamName: homeTeamName,
      awayTeamId: awayTeamId,
      awayTeamName: awayTeamName,
      matchKickoff: matchKickoff,
      predictedResult: predictedResult,
      predictedHomeScore: predictedHomeScore,
      predictedAwayScore: predictedAwayScore,
      advancedPredictions: advancedPredictions,
      confidence: confidence,
    );
    return WeeklyMatchPrediction.fromJson(data);
  }

  /// Get prediction options for a match
  Future<Map<String, dynamic>> getPredictionOptions(String matchId) async {
    return await _apiService.getPredictionOptions(matchId);
  }

  /// Get global prediction settings
  Future<Map<String, dynamic>> getPredictionSettings() async {
    return await _apiService.getPredictionSettings();
  }

  /// Get authoritative prediction status from server
  Future<Map<String, dynamic>> getPredictionStatus({String? kickoff}) async {
    return await _apiService.getPredictionStatus(kickoff: kickoff);
  }
}
