import '../services/api_service.dart';

/// Unified MockApiService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class MockApiService {
  static final ApiService _apiService = ApiService();

  // Health check
  Future<Map<String, dynamic>> healthCheck() async {
    return await _apiService.getMockHealth();
  }

  // Players endpoints
  Future<List<Map<String, dynamic>>> getPlayers({
    int? teamId,
    String? position,
    String? query,
  }) async {
    return await _apiService.getMockPlayers(
      teamId: teamId,
      position: position,
      query: query,
    );
  }

  Future<Map<String, dynamic>> getPlayer(int playerId) async {
    return await _apiService.getMockPlayer(playerId);
  }

  Future<Map<String, dynamic>> getPlayerStatistics(int playerId) async {
    return await _apiService.getMockPlayerStatistics(playerId);
  }

  // Teams endpoints
  Future<List<Map<String, dynamic>>> getTeams() async {
    return await _apiService.getMockTeams();
  }

  Future<Map<String, dynamic>> getTeam(int teamId) async {
    return await _apiService.getMockTeam(teamId);
  }

  Future<Map<String, dynamic>> createTeam(Map<String, dynamic> teamData) async {
    return await _apiService.createMockTeam(teamData);
  }

  Future<Map<String, dynamic>> updateTeam(Map<String, dynamic> teamData) async {
    return await _apiService.updateMockTeam(teamData);
  }

  // Formations endpoints
  Future<List<Map<String, dynamic>>> getFormations() async {
    return await _apiService.getMockFormations();
  }

  // Coaches endpoints
  Future<List<Map<String, dynamic>>> getCoaches() async {
    return await _apiService.getMockCoaches();
  }

  // Fixtures endpoints
  Future<List<Map<String, dynamic>>> getFixtures() async {
    return await _apiService.getMockFixtures();
  }

  Future<Map<String, dynamic>> getFixture(int fixtureId) async {
    return await _apiService.getMockFixture(fixtureId);
  }

  // Matches endpoints
  Future<List<Map<String, dynamic>>> getCompletedMatches() async {
    return await _apiService.getMockCompletedMatches();
  }

  Future<List<Map<String, dynamic>>> getUpcomingMatches() async {
    return await _apiService.getMockUpcomingMatches();
  }

  // Standings endpoint
  Future<List<Map<String, dynamic>>> getStandings() async {
    return await _apiService.getMockStandings();
  }

  // Points endpoints
  Future<Map<String, dynamic>> getPoints({String? playerId}) async {
    return await _apiService.getMockPoints(playerId: playerId);
  }

  Future<Map<String, dynamic>> updatePoints(Map<String, dynamic> pointsData) async {
    return await _apiService.updateMockPoints(pointsData);
  }

  // Users endpoints
  Future<Map<String, dynamic>> createUser(Map<String, dynamic> userData) async {
    return await _apiService.createMockUser(userData);
  }

  Future<Map<String, dynamic>> mockLogin(Map<String, dynamic> loginData) async {
    return await _apiService.mockLogin(loginData);
  }

  Future<List<Map<String, dynamic>>> getUserTeams(String userId) async {
    return await _apiService.getMockUserTeams(userId);
  }

  // Transfers endpoints
  Future<List<Map<String, dynamic>>> getTransfers() async {
    return await _apiService.getMockTransfers();
  }

  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> transferData) async {
    return await _apiService.createMockTransfer(transferData);
  }

  // Trades endpoints
  Future<List<Map<String, dynamic>>> getTrades() async {
    return await _apiService.getMockTrades();
  }

  Future<Map<String, dynamic>> createTrade(Map<String, dynamic> tradeData) async {
    return await _apiService.createMockTrade(tradeData);
  }

  // Additional data endpoints
  Future<Map<String, dynamic>> getHistoricalStats() async {
    return await _apiService.getMockHistoricalStats();
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    return await _apiService.getMockNotifications();
  }

  Future<Map<String, dynamic>> getHowToPlay() async {
    return await _apiService.getMockHowToPlay();
  }

  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    return await _apiService.getMockLeaderboard();
  }

  // Cache management endpoints
  Future<Map<String, dynamic>> getCacheStatus() async {
    return await _apiService.getMockCacheStatus();
  }

  Future<Map<String, dynamic>> clearCache() async {
    return await _apiService.clearMockCache();
  }
}
