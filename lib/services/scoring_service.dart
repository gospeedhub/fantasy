import '../services/api_service.dart';

/// Unified ScoringService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class ScoringService {
  static final ApiService _apiService = ApiService();

  /// Get active scoring configuration
  Future<Map<String, dynamic>> getScoringConfig({String? season}) async {
    return await _apiService.getScoringConfig(season: season);
  }

  /// Update scoring configuration
  Future<Map<String, dynamic>> updateScoringConfig(
    Map<String, dynamic> config,
  ) async {
    return await _apiService.updateScoringConfig(config);
  }

  /// Get player statistics with fantasy points
  Future<Map<String, dynamic>> getPlayerStatistics(
    String playerId, {
    String? season,
  }) async {
    return await _apiService.getPlayerStatistics(playerId, season: season);
  }

  /// Get all players with fantasy points
  Future<List<Map<String, dynamic>>> getAllPlayersWithPoints({
    String? teamId,
    String? position,
    String? query,
    String? season,
    int? gameweek,
  }) async {
    return await _apiService.getAllPlayersWithPoints(
      teamId: teamId,
      position: position,
      query: query,
      season: season,
      gameweek: gameweek,
    );
  }

  /// Ingest scoring events
  Future<Map<String, dynamic>> ingestScoringEvents(
    List<Map<String, dynamic>> events,
  ) async {
    return await _apiService.ingestScoringEvents(events);
  }

  /// Recompute scoring
  Future<Map<String, dynamic>> recomputeScoring({String? season}) async {
    return await _apiService.recomputeScoring(season: season);
  }

  /// Get points data
  Future<List<Map<String, dynamic>>> getPointsData({String? season}) async {
    return await _apiService.getPointsData(season: season);
  }

  /// Get scoring leaderboard
  Future<List<Map<String, dynamic>>> getScoringLeaderboard({
    String? season,
  }) async {
    return await _apiService.getScoringLeaderboard(season: season);
  }

  /// Test scoring system
  Future<Map<String, dynamic>> testScoring(
    Map<String, dynamic> testData,
  ) async {
    return await _apiService.testScoring(testData);
  }

  /// Get player points
  Future<List<Map<String, dynamic>>> getPlayerPoints({
    List<String>? playerIds,
    String? matchId,
    String? season,
  }) async {
    final queryParams = <String, String>{};
    if (playerIds != null) queryParams['playerIds'] = playerIds.join(',');
    if (matchId != null) queryParams['matchId'] = matchId;
    if (season != null) queryParams['season'] = season;

    return await _apiService.getPointsData(season: season);
  }

  /// Get leaderboard
  Future<Map<String, dynamic>> getLeaderboard({
    String scope = 'weekly',
    required String key,
    String? season,
  }) async {
    final data = await _apiService.getScoringLeaderboard(season: season);
    return {'leaderboard': data, 'scope': scope, 'key': key};
  }

  /// Test scoring with specific parameters
  Future<Map<String, dynamic>> testScoringWithParams({
    required Map<String, dynamic> stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) async {
    return await _apiService.testScoring({
      'stats': stats,
      'position': position,
      'ruleset': ruleset,
    });
  }

  /// Project points locally
  int projectPointsLocally({
    required Map<String, dynamic> stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    // This is a local calculation, not an API call
    // For now, return a simple calculation
    try {
      final goals = (stats['goals'] ?? 0) as int;
      final assists = (stats['assists'] ?? 0) as int;
      final cleanSheets = (stats['cleanSheets'] ?? 0) as int;

      int points = 0;
      points += goals * 4; // 4 points per goal
      points += assists * 3; // 3 points per assist
      points += cleanSheets * 4; // 4 points per clean sheet

      return points;
    } catch (e) {
      return 0;
    }
  }

  /// Score player locally
  Map<String, dynamic> scorePlayerLocally({
    required Map<String, dynamic> stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    // This is a local calculation, not an API call
    try {
      final points = projectPointsLocally(
        stats: stats,
        position: position,
        ruleset: ruleset,
      );

      return {
        'points': points,
        'stats': stats,
        'position': position,
        'ruleset': ruleset,
      };
    } catch (e) {
      return {'points': 0, 'error': e.toString()};
    }
  }
}
