import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../services/api_service.dart';

/// Unified PremierLeagueService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class PremierLeagueService {
  static final ApiService _apiService = ApiService();
  
  // Get all Premier League teams
  Future<List<PremierLeagueTeam>> getAllTeams() async {
    return await _apiService.getPremierLeagueTeams();
  }

  // Get team by ID
  Future<PremierLeagueTeam> getTeamById(String teamId) async {
    return await _apiService.getPremierLeagueTeam(teamId);
  }

  // Get team players
  Future<List<PremierLeaguePlayer>> getTeamPlayers(String teamId) async {
    return await _apiService.getPremierLeagueTeamPlayers(teamId);
  }

  // Get ALL players from ALL teams (for team builder)
  Future<List<PremierLeaguePlayer>> getAllPlayers() async {
    try {
      final response = await _apiService.getMockPlayers();
      return response.map((player) => PremierLeaguePlayer.fromJson(player)).toList();
    } catch (e) {
      print('[ERROR] PremierLeagueService: Failed to fetch all players: $e');
      // Try alternative endpoint if mock fails
      try {
        final alternativeResponse = await _apiService.getMockPlayers(query: '');
        return alternativeResponse.map((player) => PremierLeaguePlayer.fromJson(player)).toList();
      } catch (alternativeError) {
        print('[ERROR] PremierLeagueService: Failed to fetch all players from alternative endpoint: $alternativeError');
        throw Exception('Failed to fetch all players from both endpoints: $e');
      }
    }
  }

  // Get team statistics
  Future<Map<String, dynamic>> getTeamStats(String teamId) async {
    return await _apiService.getPremierLeagueTeamStats(teamId);
  }

  // Get league table
  Future<List<Map<String, dynamic>>> getLeagueTable() async {
    return await _apiService.getPremierLeagueTable();
  }

  // Get fixtures
  Future<List<Map<String, dynamic>>> getFixtures() async {
    return await _apiService.getPremierLeagueFixtures();
  }

  // Get formations
  Future<List<Formation>> getFormations() async {
    try {
      final data = await _apiService.getMockFormations();
      return data.map((formation) => Formation.fromJson(formation)).toList();
    } catch (e) {
      print('[ERROR] PremierLeagueService: Failed to fetch formations: $e');
      throw Exception('Failed to fetch formations: $e');
    }
  }

  // Get player statistics
  Future<Map<String, dynamic>> getPlayerStats(String playerId) async {
    return await _apiService.getPremierLeaguePlayerStats(playerId);
  }

  // Get player details with statistics
  Future<PremierLeaguePlayer> getPlayerDetails(String playerId) async {
    final data = await _apiService.getPremierLeaguePlayerDetails(playerId);
    return PremierLeaguePlayer.fromJson(data);
  }

  // Get coaches
  Future<List<Coach>> getCoaches() async {
    try {
      final data = await _apiService.getMockCoaches();
      return data.map((coach) => Coach.fromJson(coach)).toList();
    } catch (e) {
      print('[ERROR] PremierLeagueService: Failed to fetch coaches: $e');
      throw Exception('Failed to fetch coaches: $e');
    }
  }

  // Get completed matches
  Future<List<Map<String, dynamic>>> getCompletedMatches() async {
    return await _apiService.getMockCompletedMatches();
  }

  // Get upcoming matches
  Future<List<Map<String, dynamic>>> getUpcomingMatches() async {
    return await _apiService.getMockUpcomingMatches();
  }

  // Get standings
  Future<List<Map<String, dynamic>>> getStandings() async {
    return await _apiService.getMockStandings();
  }

  // Get points
  Future<Map<String, dynamic>> getPoints({String? playerId}) async {
    return await _apiService.getMockPoints(playerId: playerId);
  }

  // Update points
  Future<Map<String, dynamic>> updatePoints(Map<String, dynamic> pointsData) async {
    return await _apiService.updateMockPoints(pointsData);
  }

  // Get leaderboard
  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    return await _apiService.getMockLeaderboard();
  }

  // Get notifications
  Future<List<Map<String, dynamic>>> getNotifications() async {
    return await _apiService.getMockNotifications();
  }

  // Get how to play
  Future<Map<String, dynamic>> getHowToPlay() async {
    return await _apiService.getMockHowToPlay();
  }

  // Get historical stats
  Future<Map<String, dynamic>> getHistoricalStats() async {
    return await _apiService.getMockHistoricalStats();
  }

  // Get transfers
  Future<List<Map<String, dynamic>>> getTransfers() async {
    return await _apiService.getMockTransfers();
  }

  // Create transfer
  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> transferData) async {
    return await _apiService.createMockTransfer(transferData);
  }

  // Get trades
  Future<List<Map<String, dynamic>>> getTrades() async {
    return await _apiService.getMockTrades();
  }

  // Create trade
  Future<Map<String, dynamic>> createTrade(Map<String, dynamic> tradeData) async {
    return await _apiService.createMockTrade(tradeData);
  }

  // Create user
  Future<Map<String, dynamic>> createUser(Map<String, dynamic> userData) async {
    return await _apiService.createMockUser(userData);
  }

  // Mock login
  Future<Map<String, dynamic>> mockLogin(Map<String, dynamic> loginData) async {
    return await _apiService.mockLogin(loginData);
  }

  // Get user teams
  Future<List<Map<String, dynamic>>> getUserTeams(String userId) async {
    return await _apiService.getMockUserTeams(userId);
  }

  // Get cache status
  Future<Map<String, dynamic>> getCacheStatus() async {
    return await _apiService.getMockCacheStatus();
  }

  // Clear cache
  Future<Map<String, dynamic>> clearCache() async {
    return await _apiService.clearMockCache();
  }

  /// Clear all premier league service data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] PremierLeagueService: Clearing all premier league service data...');
      // PremierLeagueService doesn't store local state, so just log
      print('[SUCCESS] PremierLeagueService: All premier league service data cleared');
    } catch (e) {
      print('[ERROR] PremierLeagueService: Error clearing data: $e');
    }
  }
}
