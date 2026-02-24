import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/scoring_service.dart';
import '../models/scoring_model.dart';

class ScoringController extends GetxController {
  // Get ScoringService lazily to avoid initialization order issues
  ScoringService get _scoringService => ScoringService();

  // Observable variables
  final Rx<Map<String, dynamic>> scoringConfig = Rx<Map<String, dynamic>>({});
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxList<Map<String, dynamic>> playerStatistics =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> leaderboard = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadScoringConfig();
  }

  /// Load scoring configuration
  Future<void> loadScoringConfig({String? season}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final config = await _scoringService.getScoringConfig(season: season);
      scoringConfig.value = config;
    } catch (e) {
      errorMessage.value = 'Failed to load scoring configuration: $e';
      print('Error loading scoring config: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Get player statistics
  Future<Map<String, dynamic>?> getPlayerStatistics(
    String playerId, {
    String? season,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final stats = await _scoringService.getPlayerStatistics(
        playerId,
        season: season,
      );
      return stats;
    } catch (e) {
      errorMessage.value = 'Failed to load player statistics: $e';
      print('Error loading player statistics: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Get all players with fantasy points
  Future<List<Map<String, dynamic>>> getAllPlayersWithPoints({
    String? teamId,
    String? position,
    String? query,
    String? season,
    int? gameweek,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final players = await _scoringService.getAllPlayersWithPoints(
        teamId: teamId,
        position: position,
        query: query,
        season: season,
        gameweek: gameweek,
      );
      return players;
    } catch (e) {
      errorMessage.value = 'Failed to load players with points: $e';
      print('Error loading players with points: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  /// Get player points
  Future<List<Map<String, dynamic>>> getPlayerPoints({
    List<String>? playerIds,
    String? matchId,
    String? season,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final points = await _scoringService.getPlayerPoints(
        playerIds: playerIds,
        matchId: matchId,
        season: season,
      );
      return points;
    } catch (e) {
      errorMessage.value = 'Failed to load player points: $e';
      print('Error loading player points: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  /// Get leaderboard
  Future<Map<String, dynamic>?> getLeaderboard({
    String scope = 'weekly',
    required String key,
    String? season,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final data = await _scoringService.getLeaderboard(
        scope: scope,
        key: key,
        season: season,
      );

      if (data['leaderboard'] != null) {
        leaderboard.value = List<Map<String, dynamic>>.from(
          data['leaderboard'],
        );
      }

      return data;
    } catch (e) {
      errorMessage.value = 'Failed to load leaderboard: $e';
      print('Error loading leaderboard: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Test scoring function
  Future<Map<String, dynamic>?> testScoring({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final result = await _scoringService.testScoringWithParams(
        stats: stats.toJson(),
        position: position,
        ruleset: ruleset,
      );
      return result;
    } catch (e) {
      errorMessage.value = 'Failed to test scoring: $e';
      print('Error testing scoring: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Project points locally
  int projectPointsLocally({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    try {
      return _scoringService.projectPointsLocally(
        stats: stats.toJson(),
        position: position,
        ruleset: ruleset,
      );
    } catch (e) {
      print('Error projecting points locally: $e');
      return 0;
    }
  }

  /// Score player locally
  ScoringResult scorePlayerLocally({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    try {
      final result = _scoringService.scorePlayerLocally(
        stats: stats.toJson(),
        position: position,
        ruleset: ruleset,
      );
      // Convert Map<String, dynamic> to ScoringResult
      return ScoringResult(
        pointsTotal: result['points'] ?? 0,
        breakdown: Map<String, int>.from(result['breakdown'] ?? {}),
      );
    } catch (e) {
      print('Error scoring player locally: $e');
      return const ScoringResult(pointsTotal: 0, breakdown: {});
    }
  }

  /// Clear error message
  void clearError() {
    errorMessage.value = '';
  }

  /// Get current scoring ruleset
  Map<String, dynamic> get currentRuleset {
    return scoringConfig.value.isNotEmpty
        ? scoringConfig.value
        : ScoringSystem.defaultConfig;
  }

  /// Check if scoring config is loaded
  bool get isConfigLoaded => scoringConfig.value.isNotEmpty;

  /// Get scoring breakdown description
  String getBreakdownDescription(String factor) {
    return ScoringSystem.getBreakdownDescription(factor);
  }

  /// Get position color
  Color getPositionColor(String position) {
    return ScoringSystem.getPositionColor(position);
  }

  /// Get position display name
  String getPositionDisplayName(String position) {
    return ScoringSystem.getPositionDisplayName(position);
  }

  /// Get points color
  Color getPointsColor(int points) {
    return ScoringSystem.getPointsColor(points);
  }

  /// Format points display
  String formatPoints(int points) {
    return ScoringSystem.formatPoints(points);
  }

  /// Clear all scoring data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] ScoringController: Clearing all scoring data...');

      // Clear all reactive variables
      scoringConfig.value = {};
      isLoading.value = false;
      errorMessage.value = '';
      playerStatistics.clear();
      leaderboard.clear();

      print('[SUCCESS] ScoringController: All scoring data cleared');
    } catch (e) {
      print('[ERROR] ScoringController: Error clearing data: $e');
    }
  }
}
