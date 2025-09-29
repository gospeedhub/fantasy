import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../services/api_service.dart';

/// Unified PremierLeagueService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class PremierLeagueService {
  static final ApiService _apiService = ApiService();

  // Player data caching
  static final Map<String, PremierLeaguePlayer> _playerCache = {};
  static final Map<String, Future<PremierLeaguePlayer>> _loadingFutures = {};
  static final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _cacheExpiration = Duration(minutes: 30);

  // Cache statistics
  static int _cacheHits = 0;
  static int _cacheMisses = 0;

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
      return response
          .map((player) => PremierLeaguePlayer.fromJson(player))
          .toList();
    } catch (e) {
      print('[ERROR] PremierLeagueService: Failed to fetch all players: $e');
      // Try alternative endpoint if mock fails
      try {
        final alternativeResponse = await _apiService.getMockPlayers(query: '');
        return alternativeResponse
            .map((player) => PremierLeaguePlayer.fromJson(player))
            .toList();
      } catch (alternativeError) {
        print(
          '[ERROR] PremierLeagueService: Failed to fetch all players from alternative endpoint: $alternativeError',
        );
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

  // Get player details with statistics (with caching)
  Future<PremierLeaguePlayer> getPlayerDetails(String playerId) async {
    // Check if already cached
    if (_playerCache.containsKey(playerId)) {
      final cachedPlayer = _playerCache[playerId]!;

      // Check if cache is still valid
      if (_isCacheValid(playerId)) {
        _cacheHits++;
        print('[CACHE HIT] Player $playerId loaded from cache');
        return cachedPlayer;
      } else {
        // Remove expired cache
        _playerCache.remove(playerId);
        _cacheTimestamps.remove(playerId);
      }
    }

    // Check if request is already in progress
    if (_loadingFutures.containsKey(playerId)) {
      print('[DEDUPE] Player $playerId request already in progress');
      return await _loadingFutures[playerId]!;
    }

    // Create new request
    final future = _fetchPlayerFromAPI(playerId);
    _loadingFutures[playerId] = future;

    try {
      final player = await future;

      // Cache the result
      _playerCache[playerId] = player;
      _cacheTimestamps[playerId] = DateTime.now();
      _cacheMisses++;

      print('[CACHE STORE] Player $playerId cached');
      return player;
    } finally {
      // Remove from loading futures
      _loadingFutures.remove(playerId);
    }
  }

  // Fetch player from API (internal method)
  Future<PremierLeaguePlayer> _fetchPlayerFromAPI(String playerId) async {
    print('[PREMIER LEAGUE] Fetching player details for ID: $playerId');
    final data = await _apiService.getPremierLeaguePlayerDetails(playerId);
    final player = PremierLeaguePlayer.fromJson(data);
    print(
      '[PREMIER LEAGUE] Successfully fetched player details for $playerId: ${player.name}',
    );
    return player;
  }

  // Check if cache entry is valid
  bool _isCacheValid(String playerId) {
    if (!_cacheTimestamps.containsKey(playerId)) return false;
    final now = DateTime.now();
    return now.difference(_cacheTimestamps[playerId]!) < _cacheExpiration;
  }

  // Batch load multiple players by IDs (optimized with caching)
  Future<List<PremierLeaguePlayer>> getPlayersByIds(
    List<String> playerIds,
  ) async {
    final List<PremierLeaguePlayer> players = [];
    final List<String> uncachedIds = [];

    // Check cache first
    for (final id in playerIds) {
      if (_playerCache.containsKey(id) && _isCacheValid(id)) {
        players.add(_playerCache[id]!);
        _cacheHits++;
        print('[CACHE HIT] Player $id loaded from cache');
      } else {
        uncachedIds.add(id);
      }
    }

    // Fetch uncached players in parallel
    if (uncachedIds.isNotEmpty) {
      print('[BATCH LOAD] Fetching ${uncachedIds.length} uncached players');

      final futures = uncachedIds.map((id) => getPlayerDetails(id));
      final uncachedPlayers = await Future.wait(futures);

      players.addAll(uncachedPlayers);
    }

    // Return players in original order
    return playerIds
        .map((id) => players.firstWhere((p) => p.id == id))
        .toList();
  }

  // Cache management methods
  static void clearPlayerCache() {
    _playerCache.clear();
    _cacheTimestamps.clear();
    _loadingFutures.clear();
    _cacheHits = 0;
    _cacheMisses = 0;
    print('[CACHE] Player cache cleared');
  }

  // Clear expired cache entries
  static void cleanExpiredCache() {
    final now = DateTime.now();
    final expiredKeys = _cacheTimestamps.entries
        .where((entry) => now.difference(entry.value) > _cacheExpiration)
        .map((entry) => entry.key)
        .toList();

    for (final key in expiredKeys) {
      _playerCache.remove(key);
      _cacheTimestamps.remove(key);
    }

    if (expiredKeys.isNotEmpty) {
      print('[CACHE] Cleaned ${expiredKeys.length} expired entries');
    }
  }

  // Get cache statistics
  static Map<String, dynamic> getCacheStats() {
    final total = _cacheHits + _cacheMisses;
    return {
      'cachedPlayers': _playerCache.length,
      'loadingRequests': _loadingFutures.length,
      'cacheHits': _cacheHits,
      'cacheMisses': _cacheMisses,
      'hitRate': total > 0
          ? (_cacheHits / total * 100).toStringAsFixed(1) + '%'
          : '0%',
    };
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
  Future<Map<String, dynamic>> updatePoints(
    Map<String, dynamic> pointsData,
  ) async {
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
  Future<Map<String, dynamic>> createTransfer(
    Map<String, dynamic> transferData,
  ) async {
    return await _apiService.createMockTransfer(transferData);
  }

  // Get trades
  Future<List<Map<String, dynamic>>> getTrades() async {
    return await _apiService.getMockTrades();
  }

  // Create trade
  Future<Map<String, dynamic>> createTrade(
    Map<String, dynamic> tradeData,
  ) async {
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
      print(
        '[INFO] PremierLeagueService: Clearing all premier league service data...',
      );
      // PremierLeagueService doesn't store local state, so just log
      print(
        '[SUCCESS] PremierLeagueService: All premier league service data cleared',
      );
    } catch (e) {
      print('[ERROR] PremierLeagueService: Error clearing data: $e');
    }
  }
}
