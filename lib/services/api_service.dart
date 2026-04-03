import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../utils/network_config.dart';
import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/league_model.dart';
import '../models/user_team_model.dart';

/// API Response wrapper class
class ApiResponse {
  final bool success;
  final dynamic data;
  final String message;

  ApiResponse({
    required this.success,
    required this.data,
    required this.message,
  });
}

/// Unified API Service for all backend communication
/// This service consolidates all API calls into a single, consistent interface
class ApiService {
  // Singleton pattern
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Base URLs for different API domains
  static const String _mockBaseUrl = '/api/mock';
  static const String _premierLeagueBaseUrl = '/api/premier-league';
  static const String _leagueBaseUrl = '/api/leagues';
  static const String _scoringBaseUrl = '/api/scoring';
  static const String _predictionBaseUrl = '/api/predictions';
  static const String _apiFootballBaseUrl = '/api/api-football';
  static const String _referralBaseUrl = '/api/referral';
  static const String _pointsBaseUrl = '/api/points';
  static const String _weeklyBaseUrl = '/api/weekly';

  /// Get current user ID
  Future<String> _getCurrentUserId() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }
    return user.uid;
  }

  /// Get current user ID (public method)
  Future<String> getCurrentUserId() async {
    return await _getCurrentUserId();
  }

  // Simple token cache to prevent multiple concurrent getIdToken() calls
  String? _cachedToken;
  DateTime? _tokenCacheTime;
  Future<Map<String, String>>? _pendingAuthHeaders;

  /// Get authentication headers for authenticated requests
  Future<Map<String, String>> get _authHeaders async {
    // If there's an active request for headers, wait for it
    if (_pendingAuthHeaders != null) {
      return await _pendingAuthHeaders!;
    }

    _pendingAuthHeaders = _getAuthHeadersInternal();
    try {
      final headers = await _pendingAuthHeaders!;
      return headers;
    } finally {
      _pendingAuthHeaders = null;
    }
  }

  Future<Map<String, String>> _getAuthHeadersInternal() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('[ERROR] ApiService: User not authenticated');
        throw Exception('User not authenticated');
      }

      // Check cache (valid for 30 seconds)
      if (_cachedToken != null &&
          _tokenCacheTime != null &&
          DateTime.now().difference(_tokenCacheTime!) <
              const Duration(seconds: 30)) {
        return {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_cachedToken',
          'user-id': user.uid,
        };
      }

      // Get fresh token with timeout
      final token = await user.getIdToken().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          print('[ERROR] ApiService: getIdToken timed out');
          // If we have an expired token, try it anyway as a last resort
          if (_cachedToken != null) return _cachedToken!;
          throw Exception('Authentication token request timed out');
        },
      );

      _cachedToken = token;
      _tokenCacheTime = DateTime.now();

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'user-id': user.uid,
      };
      return headers;
    } catch (e) {
      print('[ERROR] ApiService: Error getting auth headers: $e');
      rethrow;
    }
  }

  /// Generic HTTP GET method with retry logic
  Future<dynamic> _get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requiresAuth = true,
  }) async {
    return await _makeRequestWithRetry(() async {
      var url = Uri.parse('${NetworkConfig.backendUrl}$endpoint');

      // Preserve existing query parameters from endpoint and merge with queryParams
      if (queryParams != null && queryParams.isNotEmpty) {
        final Map<String, dynamic> params = Map.from(url.queryParameters);
        params.addAll(queryParams);
        url = url.replace(queryParameters: params);
      }

      final headers = requiresAuth
          ? await _authHeaders
          : {'Content-Type': 'application/json'};

      print('[NETWORK] ApiService: GET $url');
      print('[SECURITY] ApiService: Headers: ${headers.keys.join(', ')}');
      print('[DEBUG] ApiService: Backend URL: ${NetworkConfig.backendUrl}');

      final response = await http
          .get(url, headers: headers)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timeout after 30 seconds');
            },
          );

      print('[INFO] ApiService: Response status: ${response.statusCode}');
      if (response.statusCode != 200) {
        print('[ERROR] ApiService: Error response: ${response.body}');
      }

      return _handleResponse(response);
    }, 'GET $endpoint');
  }

  /// Generic HTTP POST method with retry logic
  Future<dynamic> _post(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    return await _makeRequestWithRetry(() async {
      final url = Uri.parse('${NetworkConfig.backendUrl}$endpoint');
      final headers = requiresAuth
          ? await _authHeaders
          : {'Content-Type': 'application/json'};

      print('[NETWORK] ApiService: POST $url');
      final response = await http
          .post(
            url,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timeout after 30 seconds');
            },
          );

      return _handleResponse(response);
    }, 'POST $endpoint');
  }

  /// Generic HTTP PUT method with retry logic
  Future<dynamic> _put(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    return await _makeRequestWithRetry(() async {
      final url = Uri.parse('${NetworkConfig.backendUrl}$endpoint');
      final headers = requiresAuth
          ? await _authHeaders
          : {'Content-Type': 'application/json'};

      print('[NETWORK] ApiService: PUT $url');
      final response = await http
          .put(
            url,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timeout after 30 seconds');
            },
          );

      return _handleResponse(response);
    }, 'PUT $endpoint');
  }

  /// Generic HTTP DELETE method with retry logic
  Future<dynamic> _delete(String endpoint, {bool requiresAuth = true}) async {
    return await _makeRequestWithRetry(() async {
      final url = Uri.parse('${NetworkConfig.backendUrl}$endpoint');
      final headers = requiresAuth
          ? await _authHeaders
          : {'Content-Type': 'application/json'};

      print('[NETWORK] ApiService: DELETE $url');
      final response = await http
          .delete(url, headers: headers)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timeout after 30 seconds');
            },
          );

      return _handleResponse(response);
    }, 'DELETE $endpoint');
  }

  /// Make HTTP request with retry logic for unstable connections
  Future<dynamic> _makeRequestWithRetry(
    Future<dynamic> Function() requestFunction,
    String operation,
  ) async {
    int maxRetries = 3;
    int retryDelay = 1000; // Start with 1 second

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        return await requestFunction();
      } catch (e) {
        final errorMessage = e.toString();
        final isConnectionError =
            errorMessage.contains('Connection closed') ||
            errorMessage.contains('Connection refused') ||
            errorMessage.contains('timeout') ||
            errorMessage.contains('SocketException') ||
            errorMessage.contains('HandshakeException') ||
            errorMessage.contains('Connection terminated') ||
            errorMessage.contains(
              'Failed to fetch',
            ) || // Web browser network error
            errorMessage.contains('ClientException'); // HTTP client errors

        if (isConnectionError && attempt < maxRetries) {
          print(
            '[WARNING] ApiService: $operation failed (attempt $attempt/$maxRetries): $e',
          );
          print('[REFRESHING] ApiService: Retrying in ${retryDelay}ms...');

          await Future.delayed(Duration(milliseconds: retryDelay));
          retryDelay *= 2; // Exponential backoff
          continue;
        } else {
          print(
            '[ERROR] ApiService: $operation failed after $attempt attempts: $e',
          );
          rethrow;
        }
      }
    }

    throw Exception('Max retries exceeded for $operation');
  }

  /// Handle HTTP response and convert to appropriate format
  dynamic _handleResponse(http.Response response) {
    print('[INFO] ApiService: Response status: ${response.statusCode}');

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;

      try {
        final data = json.decode(response.body);
        return data;
      } catch (e) {
        print('[ERROR] ApiService: JSON decode error: $e');
        return response.body;
      }
    } else {
      String errorMessage = 'HTTP ${response.statusCode}';
      try {
        final errorData = json.decode(response.body);
        errorMessage = errorData['error'] ?? errorMessage;
      } catch (e) {
        errorMessage = response.body.isNotEmpty ? response.body : errorMessage;
      }
      throw Exception(errorMessage);
    }
  }

  // ============================================================================
  // PUBLIC WRAPPER METHODS FOR GENERAL API CALLS
  // ============================================================================

  /// Public GET method wrapper
  Future<ApiResponse> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requiresAuth = true,
  }) async {
    try {
      final response = await _get(
        endpoint,
        queryParams: queryParams,
        requiresAuth: requiresAuth,
      );
      return ApiResponse(success: true, data: response, message: 'Success');
    } catch (e) {
      return ApiResponse(success: false, data: null, message: e.toString());
    }
  }

  /// Public POST method wrapper
  Future<ApiResponse> post(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    try {
      final response = await _post(
        endpoint,
        body: body,
        requiresAuth: requiresAuth,
      );
      return ApiResponse(success: true, data: response, message: 'Success');
    } catch (e) {
      return ApiResponse(success: false, data: null, message: e.toString());
    }
  }

  // ============================================================================
  // MOCK DATA ENDPOINTS
  // ============================================================================

  /// Health check for mock data service
  Future<Map<String, dynamic>> getMockHealth() async {
    return await _get('$_mockBaseUrl/health', requiresAuth: false);
  }

  /// Get all players with optional filters
  Future<List<Map<String, dynamic>>> getMockPlayers({
    int? teamId,
    String? position,
    String? query,
  }) async {
    final queryParams = <String, String>{};
    if (teamId != null) queryParams['teamId'] = teamId.toString();
    if (position != null) queryParams['position'] = position;
    if (query != null) queryParams['q'] = query;

    final data = await _get(
      '$_mockBaseUrl/players',
      queryParams: queryParams,
      requiresAuth: false,
    );
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get specific player by ID
  Future<Map<String, dynamic>> getMockPlayer(int playerId) async {
    return await _get('$_mockBaseUrl/players/$playerId', requiresAuth: false);
  }

  /// Get player statistics
  Future<Map<String, dynamic>> getMockPlayerStatistics(int playerId) async {
    return await _get(
      '$_mockBaseUrl/players/$playerId/statistics',
      requiresAuth: false,
    );
  }

  /// Get all teams
  Future<List<Map<String, dynamic>>> getMockTeams() async {
    final data = await _get('$_mockBaseUrl/teams', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get specific team by ID
  Future<Map<String, dynamic>> getMockTeam(int teamId) async {
    return await _get('$_mockBaseUrl/teams/$teamId', requiresAuth: false);
  }

  /// Create new team
  Future<Map<String, dynamic>> createMockTeam(
    Map<String, dynamic> teamData,
  ) async {
    return await _post(
      '$_mockBaseUrl/teams',
      body: teamData,
      requiresAuth: false,
    );
  }

  /// Update team
  Future<Map<String, dynamic>> updateMockTeam(
    Map<String, dynamic> teamData,
  ) async {
    return await _put(
      '$_mockBaseUrl/teams',
      body: teamData,
      requiresAuth: false,
    );
  }

  /// Get all formations
  Future<List<Map<String, dynamic>>> getMockFormations() async {
    final data = await _get('$_mockBaseUrl/formations', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get all coaches
  Future<List<Map<String, dynamic>>> getMockCoaches() async {
    final data = await _get('$_mockBaseUrl/coaches', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get all fixtures
  Future<List<Map<String, dynamic>>> getMockFixtures() async {
    final data = await _get('$_mockBaseUrl/fixtures', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get specific fixture by ID
  Future<Map<String, dynamic>> getMockFixture(int fixtureId) async {
    return await _get('$_mockBaseUrl/fixtures/$fixtureId', requiresAuth: false);
  }

  /// Get completed matches
  Future<List<Map<String, dynamic>>> getMockCompletedMatches() async {
    final data = await _get(
      '$_mockBaseUrl/matches/completed',
      requiresAuth: false,
    );
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get upcoming matches
  Future<List<Map<String, dynamic>>> getMockUpcomingMatches() async {
    final data = await _get(
      '$_mockBaseUrl/matches/upcoming',
      requiresAuth: false,
    );
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get standings
  Future<List<Map<String, dynamic>>> getMockStandings() async {
    final data = await _get('$_mockBaseUrl/standings', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get league table (enhanced standings with team info)
  Future<Map<String, dynamic>> getMockLeagueTable() async {
    return await _get('$_mockBaseUrl/league-table', requiresAuth: false);
  }

  /// Get points data
  Future<Map<String, dynamic>> getMockPoints({String? playerId}) async {
    final queryParams = playerId != null ? {'playerId': playerId} : null;
    return await _get(
      '$_mockBaseUrl/points',
      queryParams: queryParams,
      requiresAuth: false,
    );
  }

  /// Update points
  Future<Map<String, dynamic>> updateMockPoints(
    Map<String, dynamic> pointsData,
  ) async {
    return await _put(
      '$_mockBaseUrl/points',
      body: pointsData,
      requiresAuth: false,
    );
  }

  /// Get leaderboard
  Future<List<Map<String, dynamic>>> getMockLeaderboard() async {
    final data = await _get('$_mockBaseUrl/leaderboard', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get notifications
  Future<List<Map<String, dynamic>>> getMockNotifications() async {
    final data = await _get('$_mockBaseUrl/notifications', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get how to play guide
  Future<Map<String, dynamic>> getMockHowToPlay() async {
    return await _get('$_mockBaseUrl/how-to-play', requiresAuth: false);
  }

  /// Get historical stats
  Future<Map<String, dynamic>> getMockHistoricalStats() async {
    return await _get('$_mockBaseUrl/historical-stats', requiresAuth: false);
  }

  /// Get transfers
  Future<List<Map<String, dynamic>>> getMockTransfers() async {
    final data = await _get('$_mockBaseUrl/transfers', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Create transfer
  Future<Map<String, dynamic>> createMockTransfer(
    Map<String, dynamic> transferData,
  ) async {
    return await _post(
      '$_mockBaseUrl/transfers',
      body: transferData,
      requiresAuth: false,
    );
  }

  /// Get trades
  Future<List<Map<String, dynamic>>> getMockTrades() async {
    final data = await _get('$_mockBaseUrl/trades', requiresAuth: false);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Create trade
  Future<Map<String, dynamic>> createMockTrade(
    Map<String, dynamic> tradeData,
  ) async {
    return await _post(
      '$_mockBaseUrl/trades',
      body: tradeData,
      requiresAuth: false,
    );
  }

  /// Create user
  Future<Map<String, dynamic>> createMockUser(
    Map<String, dynamic> userData,
  ) async {
    return await _post(
      '$_mockBaseUrl/users',
      body: userData,
      requiresAuth: false,
    );
  }

  /// Mock login
  Future<Map<String, dynamic>> mockLogin(Map<String, dynamic> loginData) async {
    return await _post(
      '$_mockBaseUrl/users/login',
      body: loginData,
      requiresAuth: false,
    );
  }

  /// Get user teams
  Future<List<Map<String, dynamic>>> getMockUserTeams(String userId) async {
    final data = await _get(
      '$_mockBaseUrl/users/$userId/teams',
      requiresAuth: false,
    );
    return List<Map<String, dynamic>>.from(data);
  }

  /// Get cache status
  Future<Map<String, dynamic>> getMockCacheStatus() async {
    return await _get('$_mockBaseUrl/cache/status', requiresAuth: false);
  }

  /// Clear cache
  Future<Map<String, dynamic>> clearMockCache() async {
    return await _delete('$_mockBaseUrl/cache', requiresAuth: false);
  }

  // ============================================================================
  // PREMIER LEAGUE ENDPOINTS
  // ============================================================================

  /// Get all Premier League teams
  Future<List<PremierLeagueTeam>> getPremierLeagueTeams() async {
    debugPrint(
      '[REFRESHING] ApiService: Calling GET $_premierLeagueBaseUrl/teams',
    );
    final data = await _get(
      '$_premierLeagueBaseUrl/teams',
      requiresAuth: false,
    );
    debugPrint('[SUCCESS] ApiService: Received response: ${data.toString()}');

    if (data['success'] == true && data['data'] != null) {
      final teamsList = data['data'] as List;
      debugPrint(
        '[SUCCESS] ApiService: Found ${teamsList.length} teams in response',
      );

      final teams = teamsList.map((team) {
        debugPrint(
          '[REFRESHING] ApiService: Processing team: ${team.toString()}',
        );
        return PremierLeagueTeam.fromJson(team);
      }).toList();

      debugPrint(
        '[SUCCESS] ApiService: Successfully created ${teams.length} PremierLeagueTeam objects',
      );
      return teams;
    }
    debugPrint(
      '[ERROR] ApiService: Invalid response format - success: ${data['success']}, data: ${data['data']}',
    );
    throw Exception('Invalid response format');
  }

  /// Get Premier League team by ID
  Future<PremierLeagueTeam> getPremierLeagueTeam(String teamId) async {
    final data = await _get(
      '$_premierLeagueBaseUrl/teams/$teamId',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return PremierLeagueTeam.fromJson(data['data']);
    }
    throw Exception('Invalid response format');
  }

  /// Get live match updates
  Future<List<Map<String, dynamic>>> getLiveMatchUpdates() async {
    debugPrint(
      '[REFRESHING] ApiService: Calling GET $_predictionBaseUrl/live-matches',
    );

    final data = await _get(
      '$_predictionBaseUrl/live-matches',
      requiresAuth: true,
    );

    debugPrint(
      '[SUCCESS] ApiService: Received live matches response: ${data.toString()}',
    );

    if (data['success'] == true && data['data'] != null) {
      final liveMatchesList = data['data'] as List;
      debugPrint(
        '[SUCCESS] ApiService: Found ${liveMatchesList.length} live matches',
      );
      return List<Map<String, dynamic>>.from(liveMatchesList);
    }

    debugPrint('[ERROR] ApiService: Invalid live matches response format');
    return [];
  }

  /// Get upcoming fixtures for home screen display
  Future<List<Map<String, dynamic>>> getUpcomingFixtures({
    int? limit,
    int? gameweek,
  }) async {
    debugPrint(
      '[REFRESHING] ApiService: Calling GET $_predictionBaseUrl/upcoming-fixtures',
    );

    final queryParams = <String, String>{};
    if (limit != null) queryParams['limit'] = limit.toString();
    if (gameweek != null) queryParams['gameweek'] = gameweek.toString();

    final data = await _get(
      '$_predictionBaseUrl/upcoming-fixtures',
      queryParams: queryParams,
      requiresAuth: false, // This endpoint doesn't require authentication
    );

    debugPrint(
      '[SUCCESS] ApiService: Received upcoming fixtures response: ${data.toString()}',
    );

    if (data['success'] == true && data['data'] != null) {
      final fixturesList = data['data'] as List;
      debugPrint(
        '[SUCCESS] ApiService: Found ${fixturesList.length} upcoming fixtures',
      );
      return List<Map<String, dynamic>>.from(fixturesList);
    }

    debugPrint('[ERROR] ApiService: Invalid upcoming fixtures response format');
    throw Exception('Failed to fetch upcoming fixtures');
  }

  /// Get global prediction settings
  Future<Map<String, dynamic>> getPredictionSettings() async {
    try {
      final data = await _get(
        '$_predictionBaseUrl/settings',
        requiresAuth: false,
      );
      if (data['success'] == true && data['data'] != null) {
        return Map<String, dynamic>.from(data['data']);
      }
      return {'status': 'scheduled', 'reason': ''};
    } catch (e) {
      debugPrint('[ERROR] ApiService: Error getting prediction settings: $e');
      return {'status': 'scheduled', 'reason': ''};
    }
  }

  /// Get authoritative prediction status from server
  Future<Map<String, dynamic>> getPredictionStatus({String? kickoff}) async {
    try {
      final queryParams = <String, String>{};
      if (kickoff != null) queryParams['kickoff'] = kickoff;

      final data = await _get(
        '$_predictionBaseUrl/status',
        queryParams: queryParams,
        requiresAuth: false,
      );

      if (data['success'] == true && data['data'] != null) {
        return Map<String, dynamic>.from(data['data']);
      }
      return {'isOpen': false, 'status': 'scheduled'};
    } catch (e) {
      debugPrint('[ERROR] ApiService: Error getting prediction status: $e');
      return {'isOpen': false, 'status': 'scheduled', 'error': e.toString()};
    }
  }

  /// Get team players
  Future<List<PremierLeaguePlayer>> getPremierLeagueTeamPlayers(
    String teamId,
  ) async {
    final data = await _get(
      '$_premierLeagueBaseUrl/teams/$teamId/players',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return (data['data'] as List)
          .map((player) => PremierLeaguePlayer.fromJson(player))
          .toList();
    }
    throw Exception('Invalid response format');
  }

  /// Get team statistics
  Future<Map<String, dynamic>> getPremierLeagueTeamStats(String teamId) async {
    final data = await _get(
      '$_premierLeagueBaseUrl/teams/$teamId/stats',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    throw Exception('Invalid response format');
  }

  /// Get league table
  Future<List<Map<String, dynamic>>> getPremierLeagueTable() async {
    final data = await _get(
      '$_premierLeagueBaseUrl/table',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Invalid response format');
  }

  /// Get fixtures
  Future<List<Map<String, dynamic>>> getPremierLeagueFixtures() async {
    final data = await _get(
      '$_premierLeagueBaseUrl/fixtures',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Invalid response format');
  }

  /// Get formations
  Future<List<Map<String, dynamic>>> getPremierLeagueFormations() async {
    final data = await _get(
      '$_premierLeagueBaseUrl/formations',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Invalid response format');
  }

  /// Get player statistics
  Future<Map<String, dynamic>> getPremierLeaguePlayerStats(
    String playerId,
  ) async {
    final data = await _get(
      '$_premierLeagueBaseUrl/players/$playerId/stats',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    throw Exception('Invalid response format');
  }

  /// Get player details from API-Football via our backend
  Future<Map<String, dynamic>> getApiFootballPlayerData(
    String playerId, {
    String? season,
  }) async {
    final queryParams = <String, String>{};
    if (season != null) queryParams['season'] = season;

    final data = await _get(
      '$_apiFootballBaseUrl/players/$playerId/statistics',
      queryParams: queryParams.isEmpty ? null : queryParams,
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    // API-Football response structure on our backend might be different
    if (data['response'] != null && (data['response'] as List).isNotEmpty) {
      return data['response'][0];
    }
    throw Exception('Invalid API-Football response format');
  }

  /// Get player details
  Future<Map<String, dynamic>> getPremierLeaguePlayerDetails(
    String playerId,
  ) async {
    final data = await _get(
      '$_premierLeagueBaseUrl/players/$playerId',
      requiresAuth: false,
    );
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    throw Exception('Invalid response format');
  }

  // ============================================================================
  // LEAGUE ENDPOINTS
  // ============================================================================

  /// Join league by invite code
  Future<League> joinLeagueByCode(String inviteCode) async {
    final data = await _post(
      '$_leagueBaseUrl/join',
      body: {'inviteCode': inviteCode},
    );

    if (data['success'] == true) {
      return League.fromJson(data['data']);
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  /// Get user's leagues
  Future<List<League>> getUserLeagues() async {
    final data = await _get('$_leagueBaseUrl/my-leagues');
    if (data['success'] == true && data['data'] != null) {
      return (data['data'] as List)
          .map((league) => League.fromJson(league))
          .toList();
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  /// Get league details
  Future<League> getLeague(String leagueId) async {
    final data = await _get('$_leagueBaseUrl/$leagueId');
    if (data['success'] == true) {
      return League.fromJson(data['data']);
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  /// Create team in league
  Future<UserTeam> createLeagueTeam(
    String leagueId,
    Map<String, dynamic> teamData,
  ) async {
    try {
      print('[REFRESHING] ApiService: Creating team in league $leagueId');
      final data = await _post(
        '$_leagueBaseUrl/$leagueId/team',
        body: teamData,
      );

      if (data['success'] == true) {
        print('[SUCCESS] ApiService: Team created successfully');
        return UserTeam.fromJson(data['data']);
      } else {
        print('[ERROR] ApiService: Team creation failed: ${data['error']}');
        throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
      }
    } catch (e) {
      print('[ERROR] ApiService: Error creating team: $e');
      rethrow;
    }
  }

  /// Get user's team in league
  Future<UserTeam> getLeagueTeam(String leagueId) async {
    try {
      print('[REFRESHING] ApiService: Getting team for league $leagueId');
      final data = await _get('$_leagueBaseUrl/$leagueId/team');

      if (data['success'] == true) {
        print('[SUCCESS] ApiService: Team retrieved successfully');
        return UserTeam.fromJson(data['data']);
      } else {
        print('[ERROR] ApiService: Failed to get team: ${data['error']}');
        throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
      }
    } catch (e) {
      print('[ERROR] ApiService: Error getting team: $e');
      rethrow;
    }
  }

  /// Get all teams in league
  Future<List<UserTeam>> getLeagueTeams(String leagueId) async {
    final data = await _get('$_leagueBaseUrl/$leagueId/teams');
    if (data['success'] == true && data['data'] != null) {
      return (data['data'] as List)
          .map((team) => UserTeam.fromJson(team))
          .toList();
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  /// Delete user's team from league
  Future<void> deleteUserTeam(String leagueId) async {
    try {
      print('[REFRESHING] ApiService: Deleting team from league $leagueId');
      final data = await _delete('$_leagueBaseUrl/$leagueId/team');

      if (data['success'] == true) {
        print('[SUCCESS] ApiService: Team deleted successfully');
      } else {
        print('[ERROR] ApiService: Team deletion failed: ${data['error']}');
        throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
      }
    } catch (e) {
      print('[ERROR] ApiService: Error deleting team: $e');
      rethrow;
    }
  }

  /// Save general fantasy team (without league ID)
  Future<Map<String, dynamic>> saveGeneralFantasyTeam(
    Map<String, dynamic> teamData,
  ) async {
    final data = await _post('$_leagueBaseUrl/fantasy-team', body: teamData);
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
    return data['data'];
  }

  /// Get general fantasy team
  Future<Map<String, dynamic>> getGeneralFantasyTeam() async {
    final data = await _get('$_leagueBaseUrl/fantasy-team');
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
    return data['data'];
  }

  /// Save draft team
  Future<Map<String, dynamic>> saveDraftTeam(
    Map<String, dynamic> draftData,
  ) async {
    final data = await _post('/api/draft-team', body: draftData);
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
    return data['data'];
  }

  /// Get draft team
  Future<Map<String, dynamic>?> getDraftTeam() async {
    final data = await _get('/api/draft-team');
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
    // Return null if no draft team found, otherwise return the data
    return data['found'] == true ? data['data'] : null;
  }

  /// Delete draft team
  Future<void> deleteDraftTeam() async {
    final data = await _delete('/api/draft-team');
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
  }

  /// Delete general fantasy team
  Future<void> deleteGeneralFantasyTeam() async {
    await _delete('$_leagueBaseUrl/fantasy-team');
  }

  /// Get user details by ID
  Future<Map<String, dynamic>> getUserDetails(String userId) async {
    final data = await _get('$_leagueBaseUrl/user/$userId');
    return data['data'];
  }

  /// Update league status
  Future<League> updateLeagueStatus(String leagueId, String status) async {
    final data = await _put(
      '$_leagueBaseUrl/$leagueId/status',
      body: {'status': status},
    );
    if (data['success'] == true) {
      return League.fromJson(data['data']);
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  /// Delete league
  Future<void> deleteLeague(String leagueId) async {
    final data = await _delete('$_leagueBaseUrl/$leagueId');
    if (data['success'] != true) {
      throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
    }
  }

  // ============================================================================
  // SCORING ENDPOINTS
  // ============================================================================

  /// Get scoring configuration
  Future<Map<String, dynamic>> getScoringConfig({String? season}) async {
    final queryParams = season != null ? {'season': season} : null;
    final data = await _get(
      '$_scoringBaseUrl/config',
      queryParams: queryParams,
    );
    if (data['success'] == true) {
      return data['data']['config'];
    }
    throw Exception('Failed to fetch scoring configuration');
  }

  /// Update scoring configuration
  Future<Map<String, dynamic>> updateScoringConfig(
    Map<String, dynamic> config,
  ) async {
    final data = await _put('$_scoringBaseUrl/config', body: config);
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to update scoring configuration');
  }

  /// Get player statistics with fantasy points
  Future<Map<String, dynamic>> getPlayerStatistics(
    String playerId, {
    String? season,
  }) async {
    final queryParams = <String, String>{};
    if (season != null) queryParams['season'] = season;

    final data = await _get(
      '$_scoringBaseUrl/players/$playerId/statistics',
      queryParams: queryParams.isEmpty ? null : queryParams,
    );
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to fetch player statistics');
  }

  /// Get all players with fantasy points
  Future<List<Map<String, dynamic>>> getAllPlayersWithPoints({
    String? teamId,
    String? position,
    String? query,
    String? season,
    int? gameweek,
  }) async {
    final queryParams = <String, String>{};
    if (teamId != null) queryParams['teamId'] = teamId;
    if (position != null) queryParams['position'] = position;
    if (query != null) queryParams['q'] = query;
    if (season != null) queryParams['season'] = season;
    if (gameweek != null) queryParams['gameweek'] = gameweek.toString();

    // Use the proper scoring endpoint that returns players with full statistics
    try {
      final data = await _get(
        '$_scoringBaseUrl/players',
        queryParams: queryParams,
      );
      if (data['success'] == true && data['data'] != null) {
        final players = List<Map<String, dynamic>>.from(
          data['data']['players'] ?? data['data'],
        );
        return players;
      }
      throw Exception('Invalid response format from scoring endpoint');
    } catch (e) {
      print(
        '[ERROR] ApiService: Failed to fetch players with points from scoring endpoint: $e',
      );
      // Fallback to mock endpoint if scoring endpoint fails
      try {
        print('[REFRESHING] ApiService: Falling back to mock endpoint...');
        final mockData = await _get(
          '$_mockBaseUrl/players',
          queryParams: queryParams,
          requiresAuth: false,
        );
        final players = List<Map<String, dynamic>>.from(mockData);

        // Add fantasy and stats fields to each player for the Players List Screen
        return players.map((player) {
          // Generate mock stats based on player position
          final stats = _generateMockStats(
            player['position'] as String? ?? 'MID',
          );
          final fantasy = _generateMockFantasy(
            player['points'] as int? ?? 0,
            stats,
          );

          // Convert relative photo URL to full URL
          final photoUrl = player['photoUrl'] as String? ?? '';
          final fullPhotoUrl = photoUrl.startsWith('http')
              ? photoUrl
              : '${NetworkConfig.backendUrl}/static$photoUrl';

          return {
            ...player,
            'photoUrl': fullPhotoUrl,
            'stats': stats,
            'fantasy': fantasy,
          };
        }).toList();
      } catch (fallbackError) {
        print(
          '[ERROR] ApiService: Failed to fetch players with points from both endpoints: $fallbackError',
        );
        throw Exception('Failed to fetch players with points: $e');
      }
    }
  }

  /// Generate mock stats for a player based on position
  Map<String, dynamic> _generateMockStats(String position) {
    final random = DateTime.now().millisecondsSinceEpoch % 100;

    switch (position) {
      case 'GK':
        return {
          'goals': 0,
          'assists': 0,
          'minutes': 90,
          'shotsOnTarget': 0,
          'keyPasses': 0,
          'cleanSheet': random > 50,
          'tackles': 0,
          'blocks': 0,
          'interceptions': 0,
          'clearances': 0,
          'saves': 3 + (random % 5),
          'penaltySaves': random % 2,
          'goalsAgainst': random % 3,
          'yellowCards': 0,
          'redCards': 0,
        };
      case 'DEF':
        return {
          'goals': random % 2,
          'assists': random % 3,
          'minutes': 90,
          'shotsOnTarget': random % 2,
          'keyPasses': random % 4,
          'cleanSheet': random > 60,
          'tackles': 2 + (random % 4),
          'blocks': 1 + (random % 3),
          'interceptions': 1 + (random % 3),
          'clearances': 3 + (random % 5),
          'saves': 0,
          'penaltySaves': 0,
          'goalsAgainst': random % 2,
          'yellowCards': random % 2,
          'redCards': 0,
        };
      case 'MID':
        return {
          'goals': random % 4,
          'assists': random % 5,
          'minutes': 90,
          'shotsOnTarget': 1 + (random % 3),
          'keyPasses': 2 + (random % 4),
          'cleanSheet': random > 70,
          'tackles': 1 + (random % 3),
          'blocks': random % 2,
          'interceptions': 1 + (random % 3),
          'clearances': 1 + (random % 3),
          'saves': 0,
          'penaltySaves': 0,
          'goalsAgainst': 0,
          'yellowCards': random % 2,
          'redCards': 0,
        };
      case 'FWD':
        return {
          'goals': 1 + (random % 4),
          'assists': random % 4,
          'minutes': 90,
          'shotsOnTarget': 2 + (random % 4),
          'keyPasses': 1 + (random % 3),
          'cleanSheet': false,
          'tackles': random % 2,
          'blocks': 0,
          'interceptions': random % 2,
          'clearances': 0,
          'saves': 0,
          'penaltySaves': 0,
          'goalsAgainst': 0,
          'yellowCards': random % 2,
          'redCards': 0,
        };
      default:
        return {
          'goals': 0,
          'assists': 0,
          'minutes': 90,
          'shotsOnTarget': 0,
          'keyPasses': 0,
          'cleanSheet': false,
          'tackles': 0,
          'blocks': 0,
          'interceptions': 0,
          'clearances': 0,
          'saves': 0,
          'penaltySaves': 0,
          'goalsAgainst': 0,
          'yellowCards': 0,
          'redCards': 0,
        };
    }
  }

  /// Generate mock fantasy points based on stats
  Map<String, dynamic> _generateMockFantasy(
    int basePoints,
    Map<String, dynamic> stats,
  ) {
    final goals = stats['goals'] as int? ?? 0;
    final assists = stats['assists'] as int? ?? 0;
    final cleanSheet = stats['cleanSheet'] as bool? ?? false;
    final saves = stats['saves'] as int? ?? 0;

    // Calculate fantasy points based on stats
    int pointsTotal = basePoints;
    pointsTotal += goals * 4; // 4 points per goal
    pointsTotal += assists * 3; // 3 points per assist
    pointsTotal += cleanSheet ? 4 : 0; // 4 points for clean sheet
    pointsTotal += saves * 1; // 1 point per save

    return {
      'pointsTotal': pointsTotal,
      'breakdown': {
        'base': basePoints,
        'goals': goals * 4,
        'assists': assists * 3,
        'cleanSheet': cleanSheet ? 4 : 0,
        'saves': saves * 1,
      },
    };
  }

  /// Ingest scoring events
  Future<Map<String, dynamic>> ingestScoringEvents(
    List<Map<String, dynamic>> events,
  ) async {
    final data = await _post(
      '$_scoringBaseUrl/ingest/events',
      body: {'events': events},
    );
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to ingest scoring events');
  }

  /// Recompute scoring
  Future<Map<String, dynamic>> recomputeScoring({String? season}) async {
    final body = season != null ? {'season': season} : null;
    final data = await _post('$_scoringBaseUrl/recompute', body: body);
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to recompute scoring');
  }

  /// Get points data
  Future<List<Map<String, dynamic>>> getPointsData({String? season}) async {
    final queryParams = season != null ? {'season': season} : null;
    final data = await _get(
      '$_scoringBaseUrl/points',
      queryParams: queryParams,
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch points data');
  }

  /// Get scoring leaderboard
  Future<List<Map<String, dynamic>>> getScoringLeaderboard({
    String? season,
  }) async {
    final queryParams = season != null ? {'season': season} : null;
    final data = await _get(
      '$_scoringBaseUrl/leaderboard',
      queryParams: queryParams,
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch scoring leaderboard');
  }

  /// Test scoring system
  Future<Map<String, dynamic>> testScoring(
    Map<String, dynamic> testData,
  ) async {
    final data = await _post('$_scoringBaseUrl/test', body: testData);
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to test scoring system');
  }

  // ============================================================================
  // PREDICTION ENDPOINTS
  // ============================================================================

  /// Create season winner prediction
  Future<Map<String, dynamic>> createSeasonWinnerPrediction({
    required String teamId,
    required String teamName,
    int? predictedGoals,
    String? topScorer,
  }) async {
    final data = await _post(
      '$_predictionBaseUrl/season-winner',
      body: {
        'predictedTeamId': teamId,
        'predictedTeamName': teamName,
        if (predictedGoals != null) 'predictedGoals': predictedGoals,
        if (topScorer != null) 'topScorer': topScorer,
      },
    );
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to create season winner prediction');
  }

  /// Get season winner prediction
  Future<Map<String, dynamic>?> getSeasonWinnerPrediction() async {
    final data = await _get(
      '$_predictionBaseUrl/season-winner/${await _getCurrentUserId()}',
    );
    if (data['success'] == true) {
      return data['data'] as Map<String, dynamic>?;
    }
    return null;
  }

  /// Get league season winner predictions
  Future<List<Map<String, dynamic>>> getLeagueSeasonWinnerPredictions(
    String leagueId,
  ) async {
    final data = await _get(
      '$_predictionBaseUrl/season-winner/league/$leagueId',
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch league season winner predictions');
  }

  /// Create weekly match prediction
  Future<Map<String, dynamic>> createWeeklyMatchPrediction({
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
    final data = await _post(
      '$_predictionBaseUrl/weekly-match',
      body: {
        'matchId': matchId,
        'homeTeamId': homeTeamId,
        'homeTeamName': homeTeamName,
        'awayTeamId': awayTeamId,
        'awayTeamName': awayTeamName,
        'predictedResult': predictedResult,
        if (predictedHomeScore != null)
          'predictedHomeScore': predictedHomeScore,
        if (predictedAwayScore != null)
          'predictedAwayScore': predictedAwayScore,
        'matchKickoff': matchKickoff.toIso8601String(),
      },
    );
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to create weekly match prediction');
  }

  /// Get weekly match prediction
  Future<Map<String, dynamic>> getWeeklyMatchPrediction(String matchId) async {
    final data = await _get('$_predictionBaseUrl/weekly-match/$matchId');
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to fetch weekly match prediction');
  }

  /// Get league weekly match predictions
  Future<List<Map<String, dynamic>>> getLeagueWeeklyMatchPredictions() async {
    final data = await _get(
      '$_predictionBaseUrl/weekly-matches/${await _getCurrentUserId()}',
    );
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch league weekly match predictions');
  }

  /// Get upcoming matches for predictions
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPredictions({
    bool filterWithin24Hours = true,
  }) async {
    final queryParam = filterWithin24Hours ? '' : '?filterWithin24Hours=false';
    final data = await _get('$_predictionBaseUrl/upcoming-matches$queryParam');
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch upcoming matches for predictions');
  }

  /// Recalculate user points from sources (Data recovery)
  Future<Map<String, dynamic>> recalculateUserPoints(String userId) async {
    final data = await _post('$_pointsBaseUrl/recalculate/$userId');
    // The unified response handler in _handleResponse already returns the JSON body
    // If it reached here with success, it means the status was 2xx
    return data ?? {};
  }

  /// Get prediction statistics
  Future<Map<String, dynamic>> getPredictionStats() async {
    final data = await _get(
      '$_predictionBaseUrl/stats/${await _getCurrentUserId()}',
    );
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Failed to fetch prediction statistics');
  }

  /// Get prediction leaderboard
  Future<List<Map<String, dynamic>>> getPredictionLeaderboard() async {
    final data = await _get('$_predictionBaseUrl/leaderboard');
    if (data['success'] == true && data['data'] != null) {
      return List<Map<String, dynamic>>.from(data['data']);
    }
    throw Exception('Failed to fetch prediction leaderboard');
  }

  /// Create advanced prediction
  Future<Map<String, dynamic>> createAdvancedPrediction({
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
    final data = await _post(
      '$_predictionBaseUrl/advanced',
      body: {
        'matchId': matchId,
        'homeTeamId': homeTeamId,
        'homeTeamName': homeTeamName,
        'awayTeamId': awayTeamId,
        'awayTeamName': awayTeamName,
        'matchKickoff': matchKickoff.toIso8601String(),
        'predictedResult': predictedResult,
        'predictedHomeScore': predictedHomeScore,
        'predictedAwayScore': predictedAwayScore,
        'moreOptions': advancedPredictions,
        'predictionConfidence': confidence,
      },
    );
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    throw Exception('Failed to create advanced prediction');
  }

  /// Get prediction options for a match
  Future<Map<String, dynamic>> getPredictionOptions(String matchId) async {
    final data = await _get('$_predictionBaseUrl/options/$matchId');
    if (data['success'] == true && data['data'] != null) {
      return data['data'];
    }
    throw Exception('Failed to fetch prediction options');
  }

  // ============================================================================
  // REFERRAL ENDPOINTS
  // ============================================================================

  /// Register user with optional referral code
  Future<Map<String, dynamic>> registerUser({
    required String displayName,
    String? referralCode,
  }) async {
    final data = await _post(
      '/api/auth/register',
      body: {
        'displayName': displayName,
        if (referralCode != null) 'referralCode': referralCode,
      },
    );

    // Backend returns: { message, user, inviteCode, inviteLink }
    // Check if we have the expected fields
    if (data['user'] != null && data['inviteCode'] != null) {
      return data; // Return the full response
    }

    // If there's an error field, throw it
    if (data['error'] != null) {
      throw Exception('Backend error: ${data['error']}');
    }

    // Fallback error
    throw Exception('Backend error: Invalid response format');
  }

  /// Get referral statistics
  Future<Map<String, dynamic>> getReferralStats(String userId) async {
    final data = await _get('$_referralBaseUrl/stats/$userId');
    return data;
  }

  /// Get referral hierarchy
  Future<Map<String, dynamic>> getReferralHierarchy(String userId) async {
    final data = await _get('$_referralBaseUrl/hierarchy/$userId');
    return data;
  }

  /// Validate referral code (public)
  Future<Map<String, dynamic>> validateReferralCodePublic(String code) async {
    final data = await _post(
      '$_referralBaseUrl/validate-code-public',
      body: {'code': code},
      requiresAuth: false,
    );
    return data;
  }

  /// Validate referral code (authenticated)
  Future<Map<String, dynamic>> validateReferralCode(String code) async {
    final data = await _post(
      '$_referralBaseUrl/validate-code',
      body: {'code': code},
    );
    return data;
  }

  /// Generate new invite code
  Future<Map<String, dynamic>> generateInviteCode() async {
    final data = await _post('$_referralBaseUrl/generate-code');
    if (data['success'] == true) {
      return data['data'];
    }
    throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
  }

  // ============================================================================
  // POINTS ENDPOINTS
  // ============================================================================

  /// Get points transactions
  Future<Map<String, dynamic>> getPointsTransactions(
    String userId, {
    int? limit,
    int? offset,
  }) async {
    final queryParams = <String, String>{};
    if (limit != null) queryParams['limit'] = limit.toString();
    if (offset != null) queryParams['offset'] = offset.toString();

    final data = await _get(
      '$_pointsBaseUrl/transactions/$userId',
      queryParams: queryParams,
    );
    return data;
  }

  // ============================================================================
  // HEALTH CHECK ENDPOINTS
  // ============================================================================

  /// Health check
  Future<Map<String, dynamic>> healthCheck() async {
    return await _get('/health', requiresAuth: false);
  }

  /// Firebase status
  Future<Map<String, dynamic>> firebaseStatus() async {
    return await _get('/firebase-status', requiresAuth: false);
  }

  // ============================================================================
  // USER ACTIVITY TRACKING
  // ============================================================================

  /// Update user activity timestamp
  /// Called when user opens app or performs any activity
  Future<Map<String, dynamic>> updateUserActivity() async {
    return await _post('/user/update-activity', body: {}, requiresAuth: true);
  }

  // ============================================================================
  // WEEKLY & GAMEWEEK ENDPOINTS
  // ============================================================================

  /// Get current gameweek info
  Future<Map<String, dynamic>> getCurrentGameweek() async {
    final response = await _get(
      '$_weeklyBaseUrl/current-gameweek',
      requiresAuth: false,
    );
    if (response['success'] == true) {
      return response['data'];
    }
    throw Exception('Failed to fetch current gameweek');
  }

  /// Get list of gameweeks that have historical data
  Future<List<int>> getGameweeksWithHistory() async {
    final response = await _get(
      '$_weeklyBaseUrl/gameweeks-with-standings',
      requiresAuth: false,
    );
    if (response['success'] == true) {
      return List<int>.from(response['data']);
    }
    throw Exception('Failed to fetch gameweek history');
  }

  /// Get historical team management stats for a specific gameweek
  Future<Map<String, dynamic>> getHistoricalTeamManagementStats(
    String userId,
    int gameweek,
  ) async {
    final response = await _get(
      '$_weeklyBaseUrl/team-management/$userId/$gameweek',
    );
    if (response['success'] == true) {
      return response['data'];
    }
    throw Exception('Failed to fetch historical team management stats');
  }

  /// Get historical user performance for a specific gameweek
  Future<Map<String, dynamic>> getHistoricalUserPerformance(
    String userId,
    int gameweek,
  ) async {
    final response = await _get(
      '$_weeklyBaseUrl/performance/$userId/$gameweek',
    );
    if (response['success'] == true) {
      return response['data'];
    }
    throw Exception('Failed to fetch historical user performance');
  }
}
