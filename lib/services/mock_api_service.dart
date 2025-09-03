import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/network_config.dart';

class MockApiService {
  // Use the real backend URL but with mock data endpoints
  static const String _baseUrl = '/api/mock';
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<Map<String, String>> get _authHeaders async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');
    
    final token = await user.getIdToken();
    
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Health check
  Future<Map<String, dynamic>> healthCheck() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/health'));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Health check failed');
    } catch (e) {
      throw Exception('Failed to connect to mock data service: $e');
    }
  }

  // Players endpoints
  Future<List<Map<String, dynamic>>> getPlayers({
    int? teamId,
    String? position,
    String? query,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (teamId != null) queryParams['teamId'] = teamId.toString();
      if (position != null) queryParams['position'] = position;
      if (query != null) queryParams['q'] = query;

      final uri = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players').replace(queryParameters: queryParams);
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch players');
    } catch (e) {
      throw Exception('Failed to fetch players: $e');
    }
  }

  Future<Map<String, dynamic>> getPlayer(int playerId) async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players/$playerId'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else if (response.statusCode == 404) {
        throw Exception('Player not found');
      }
      throw Exception('Failed to fetch player');
    } catch (e) {
      throw Exception('Failed to fetch player: $e');
    }
  }

  Future<Map<String, dynamic>> getPlayerStatistics(int playerId) async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players/$playerId/statistics'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else if (response.statusCode == 404) {
        throw Exception('Player statistics not found');
      }
      throw Exception('Failed to fetch player statistics');
    } catch (e) {
      throw Exception('Failed to fetch player statistics: $e');
    }
  }

  // Teams endpoints
  Future<List<Map<String, dynamic>>> getTeams() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/teams'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch teams');
    } catch (e) {
      throw Exception('Failed to fetch teams: $e');
    }
  }

  Future<Map<String, dynamic>> getTeam(int teamId) async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/teams/$teamId'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else if (response.statusCode == 404) {
        throw Exception('Team not found');
      }
      throw Exception('Failed to fetch team');
    } catch (e) {
      throw Exception('Failed to fetch team: $e');
    }
  }

  // Fixtures endpoints
  Future<List<Map<String, dynamic>>> getFixtures() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/fixtures'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch fixtures');
    } catch (e) {
      throw Exception('Failed to fetch fixtures: $e');
    }
  }

  Future<Map<String, dynamic>> getFixture(int fixtureId) async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/fixtures/$fixtureId'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else if (response.statusCode == 404) {
        throw Exception('Fixture not found');
      }
      throw Exception('Failed to fetch fixture');
    } catch (e) {
      throw Exception('Failed to fetch fixture: $e');
    }
  }

  // Matches endpoints
  Future<List<Map<String, dynamic>>> getCompletedMatches() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/matches/completed'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch completed matches');
    } catch (e) {
      throw Exception('Failed to fetch completed matches: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getUpcomingMatches() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/matches/upcoming'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch upcoming matches');
    } catch (e) {
      throw Exception('Failed to fetch upcoming matches: $e');
    }
  }

  // Standings endpoint
  Future<List<Map<String, dynamic>>> getStandings() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/standings'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch standings');
    } catch (e) {
      throw Exception('Failed to fetch standings: $e');
    }
  }

  // Points endpoints
  Future<Map<String, dynamic>> getPoints({int? playerId}) async {
    try {
      final queryParams = playerId != null ? {'playerId': playerId.toString()} : <String, String>{};
      final uri = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/points').replace(queryParameters: queryParams);
      final response = await http.get(uri);
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to fetch points');
    } catch (e) {
      throw Exception('Failed to fetch points: $e');
    }
  }

  Future<Map<String, dynamic>> updatePoints(Map<String, dynamic> points) async {
    try {
      final response = await http.put(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/points'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(points),
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to update points');
    } catch (e) {
      throw Exception('Failed to update points: $e');
    }
  }

  // Users endpoints
  Future<Map<String, dynamic>> registerUser(Map<String, dynamic> userData) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/users'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(userData),
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to register user');
    } catch (e) {
      throw Exception('Failed to register user: $e');
    }
  }

  Future<Map<String, dynamic>> loginUser(Map<String, dynamic> userData) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/users/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(userData),
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to login user');
    } catch (e) {
      throw Exception('Failed to login user: $e');
    }
  }

  Future<Map<String, dynamic>> getUserTeams(String userId) async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/users/$userId/teams'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to fetch user teams');
    } catch (e) {
      throw Exception('Failed to fetch user teams: $e');
    }
  }

  // Transfers endpoints
  Future<List<Map<String, dynamic>>> getTransfers() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/transfers'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch transfers');
    } catch (e) {
      throw Exception('Failed to fetch transfers: $e');
    }
  }

  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> transferData) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/transfers'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(transferData),
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to create transfer');
    } catch (e) {
      throw Exception('Failed to create transfer: $e');
    }
  }

  // Trades endpoints
  Future<List<Map<String, dynamic>>> getTrades() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/trades'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch trades');
    } catch (e) {
      throw Exception('Failed to fetch trades: $e');
    }
  }

  Future<Map<String, dynamic>> createTrade(Map<String, dynamic> tradeData) async {
    try {
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/trades'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(tradeData),
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to create trade');
    } catch (e) {
      throw Exception('Failed to create trade: $e');
    }
  }

  // Historical stats endpoint
  Future<List<Map<String, dynamic>>> getHistoricalStats() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/historical-stats'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch historical stats');
    } catch (e) {
      throw Exception('Failed to fetch historical stats: $e');
    }
  }

  // Notifications endpoint
  Future<List<Map<String, dynamic>>> getNotifications() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/notifications'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch notifications');
    } catch (e) {
      throw Exception('Failed to fetch notifications: $e');
    }
  }

  // How to play endpoint
  Future<Map<String, dynamic>> getHowToPlay() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/how-to-play'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to fetch how to play');
    } catch (e) {
      throw Exception('Failed to fetch how to play: $e');
    }
  }

  // Leaderboard endpoint
  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/leaderboard'));
      
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      throw Exception('Failed to fetch leaderboard');
    } catch (e) {
      throw Exception('Failed to fetch leaderboard: $e');
    }
  }

  // Cache management
  Future<Map<String, dynamic>> getCacheStatus() async {
    try {
      final response = await http.get(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/cache/status'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to get cache status');
    } catch (e) {
      throw Exception('Failed to get cache status: $e');
    }
  }

  Future<Map<String, dynamic>> clearCache() async {
    try {
      final response = await http.delete(Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/cache'));
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      throw Exception('Failed to clear cache');
    } catch (e) {
      throw Exception('Failed to clear cache: $e');
    }
  }
}
