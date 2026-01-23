import 'package:get/get.dart';
import '../models/team_score_model.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class TeamScoreController extends GetxController {
  final ApiService _apiService = ApiService();
  final AuthService _authService = Get.find<AuthService>();

  // Observable team scores
  final RxList<TeamScore> teamScores = <TeamScore>[].obs;
  final Rx<TeamScore?> currentWeekScore = Rx<TeamScore?>(null);
  final Rx<SeasonalTeamStats?> seasonalStats = Rx<SeasonalTeamStats?>(null);
  final RxList<TeamLeaderboardEntry> leaderboard = <TeamLeaderboardEntry>[].obs;
  
  // Loading states
  final RxBool isLoadingScores = false.obs;
  final RxBool isLoadingStats = false.obs;
  final RxBool isLoadingLeaderboard = false.obs;
  final RxBool isCalculatingScore = false.obs;

  // Error states
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    // Load initial data when controller is initialized
    loadTeamScores();
    loadSeasonalStats();
  }

  /// Load all team scores for the current user
  Future<void> loadTeamScores({String season = '2025-26'}) async {
    try {
      isLoadingScores.value = true;
      errorMessage.value = '';

      final user = _authService.user.value;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final response = await _apiService.get(
        '/api/team-scores/${user.uid}?season=$season',
      );

      if (response.success && response.data != null) {
        final scoresData = response.data['scores'] as List<dynamic>;
        teamScores.value = scoresData
            .map((score) => TeamScore.fromJson(score as Map<String, dynamic>))
            .toList();
        
        print('[STATUS] Team scores loaded: ${teamScores.length} scores');
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] Error loading team scores: $error');
      errorMessage.value = error.toString();
      teamScores.clear();
    } finally {
      isLoadingScores.value = false;
    }
  }

  /// Load team score for a specific gameweek
  Future<void> loadWeeklyScore(int gameweek, {String season = '2025-26'}) async {
    try {
      isLoadingScores.value = true;
      errorMessage.value = '';

      final user = _authService.user.value;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final response = await _apiService.get(
        '/api/team-scores/${user.uid}/weekly/$gameweek?season=$season',
      );

      if (response.success && response.data != null) {
        final scoreData = response.data['score'] as Map<String, dynamic>;
        currentWeekScore.value = TeamScore.fromJson(scoreData);
        
        print('[STATUS] Weekly score loaded for gameweek $gameweek: ${currentWeekScore.value?.totalScore} points');
      } else {
        currentWeekScore.value = null;
        if (!response.success) {
          print('[WARNING] No team score found for gameweek $gameweek');
        } else {
          throw Exception(response.message);
        }
      }
    } catch (error) {
      print('[ERROR] Error loading weekly score: $error');
      errorMessage.value = error.toString();
      currentWeekScore.value = null;
    } finally {
      isLoadingScores.value = false;
    }
  }

  /// Calculate team score for a specific gameweek
  Future<bool> calculateTeamScore(int gameweek, {String season = '2025-26'}) async {
    try {
      isCalculatingScore.value = true;
      errorMessage.value = '';

      final user = _authService.user.value;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final response = await _apiService.post(
        '/api/team-scores/${user.uid}/calculate',
        body: {
          'gameweek': gameweek,
          'season': season,
        },
      );

      if (response.success && response.data != null) {
        final scoreData = response.data['teamScore'] as Map<String, dynamic>;
        final newScore = TeamScore.fromJson(scoreData);
        
        // Update the scores list
        final existingIndex = teamScores.indexWhere(
          (score) => score.gameweek == gameweek && score.season == season,
        );
        
        if (existingIndex >= 0) {
          teamScores[existingIndex] = newScore;
        } else {
          teamScores.add(newScore);
        }
        
        // Sort by gameweek
        teamScores.sort((a, b) => a.gameweek.compareTo(b.gameweek));
        
        print('[SUCCESS] Team score calculated for gameweek $gameweek: ${newScore.totalScore} points');
        
        // Refresh seasonal stats
        await loadSeasonalStats(season: season);
        
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] Error calculating team score: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isCalculatingScore.value = false;
    }
  }

  /// Load seasonal team statistics
  Future<void> loadSeasonalStats({String season = '2025-26'}) async {
    try {
      isLoadingStats.value = true;
      errorMessage.value = '';

      final user = _authService.user.value;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final response = await _apiService.get(
        '/api/team-scores/${user.uid}/seasonal-stats?season=$season',
      );

      if (response.success && response.data != null) {
        final statsData = response.data['stats'] as Map<String, dynamic>;
        seasonalStats.value = SeasonalTeamStats.fromJson(statsData);
        
        print('[STATUS] Seasonal stats loaded: ${seasonalStats.value?.totalPoints} total points');
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] Error loading seasonal stats: $error');
      errorMessage.value = error.toString();
      seasonalStats.value = null;
    } finally {
      isLoadingStats.value = false;
    }
  }

  /// Load team leaderboard
  Future<void> loadLeaderboard({String season = '2025-26'}) async {
    try {
      isLoadingLeaderboard.value = true;
      errorMessage.value = '';

      final response = await _apiService.get(
        '/api/team-scores/leaderboard?season=$season',
      );

      if (response.success && response.data != null) {
        final leaderboardData = response.data['leaderboard'] as List<dynamic>;
        leaderboard.value = leaderboardData
            .map((entry) => TeamLeaderboardEntry.fromJson(entry as Map<String, dynamic>))
            .toList();
        
        print('[STATUS] Leaderboard loaded: ${leaderboard.length} teams');
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] Error loading leaderboard: $error');
      errorMessage.value = error.toString();
      leaderboard.clear();
    } finally {
      isLoadingLeaderboard.value = false;
    }
  }

  /// Get team score for a specific gameweek from loaded scores
  TeamScore? getScoreForGameweek(int gameweek) {
    try {
      return teamScores.firstWhere(
        (score) => score.gameweek == gameweek,
      );
    } catch (e) {
      return null;
    }
  }

  /// Get current user's rank in leaderboard
  int? getCurrentUserRank() {
    try {
      final user = _authService.user.value;
      if (user == null) return null;
      
      final userEntry = leaderboard.firstWhere(
        (entry) => entry.userId == user.uid,
      );
      return userEntry.rank;
    } catch (e) {
      return null;
    }
  }

  /// Get current user's leaderboard entry
  TeamLeaderboardEntry? getCurrentUserEntry() {
    try {
      final user = _authService.user.value;
      if (user == null) return null;
      
      return leaderboard.firstWhere(
        (entry) => entry.userId == user.uid,
      );
    } catch (e) {
      return null;
    }
  }

  /// Refresh all data
  Future<void> refreshAll({String season = '2025-26'}) async {
    await Future.wait([
      loadTeamScores(season: season),
      loadSeasonalStats(season: season),
      loadLeaderboard(season: season),
    ]);
  }

  /// Clear all data
  void clearData() {
    teamScores.clear();
    currentWeekScore.value = null;
    seasonalStats.value = null;
    leaderboard.clear();
    errorMessage.value = '';
  }
}
