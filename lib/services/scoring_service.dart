import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../utils/network_config.dart';
import '../models/scoring_model.dart';

class ScoringService {
  static const String _baseUrl = '/api/scoring';

  /// Get authentication headers
  Future<Map<String, String>> get _authHeaders async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final token = await user.getIdToken();
      return {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
    } catch (e) {
      print('Error getting auth headers: $e');
      rethrow;
    }
  }

  /// Get active scoring configuration
  Future<Map<String, dynamic>> getScoringConfig({String? season}) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/config');
      final queryParams = season != null ? <String, String>{'season': season} : <String, String>{};
      final uri = url.replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: await _authHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data']['config'];
        }
      }

      throw Exception('Failed to fetch scoring configuration');
    } catch (e) {
      print('Error fetching scoring config: $e');
      rethrow;
    }
  }

  /// Get player statistics with fantasy points
  Future<Map<String, dynamic>> getPlayerStatistics(
    String playerId, {
    String? season,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players/$playerId/statistics');
      final queryParams = season != null ? <String, String>{'season': season} : <String, String>{};
      final uri = url.replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: await _authHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to fetch player statistics');
    } catch (e) {
      print('Error fetching player statistics: $e');
      rethrow;
    }
  }

  /// Get all players with fantasy points
  Future<List<Map<String, dynamic>>> getAllPlayersWithPoints({
    String? teamId,
    String? position,
    String? query,
    String? season,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players');
      final queryParams = <String, String>{};
      
      if (teamId != null) queryParams['teamId'] = teamId;
      if (position != null) queryParams['position'] = position;
      if (query != null) queryParams['q'] = query;
      if (season != null) queryParams['season'] = season;

      final uri = url.replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: await _authHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return List<Map<String, dynamic>>.from(data['data']['players']);
        }
      }

      throw Exception('Failed to fetch players with points');
    } catch (e) {
      print('Error fetching players with points: $e');
      rethrow;
    }
  }

  /// Get current points for players
  Future<List<Map<String, dynamic>>> getPlayerPoints({
    List<String>? playerIds,
    String? matchId,
    String? season,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/points');
      final queryParams = <String, String>{};
      
      if (playerIds != null && playerIds.isNotEmpty) {
        queryParams['playerIds'] = playerIds.join(',');
      }
      if (matchId != null) {
        queryParams['matchId'] = matchId;
      }
      if (season != null) {
        queryParams['season'] = season;
      }

      final uri = url.replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: await _authHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }

      throw Exception('Failed to fetch player points');
    } catch (e) {
      print('Error fetching player points: $e');
      rethrow;
    }
  }

  /// Get leaderboard
  Future<Map<String, dynamic>> getLeaderboard({
    String scope = 'weekly',
    required String key,
    String? season,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/leaderboard');
      final queryParams = <String, String>{
        'scope': scope,
        'key': key,
      };
      
      if (season != null) {
        queryParams['season'] = season;
      }

      final uri = url.replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: await _authHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to fetch leaderboard');
    } catch (e) {
      print('Error fetching leaderboard: $e');
      rethrow;
    }
  }

  /// Test scoring function with sample data
  Future<Map<String, dynamic>> testScoring({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/test');

      final body = {
        'stats': stats.toJson(),
        'position': position,
        if (ruleset != null) 'ruleset': ruleset,
      };

      final response = await http.post(
        url,
        headers: await _authHeaders,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to test scoring function');
    } catch (e) {
      print('Error testing scoring function: $e');
      rethrow;
    }
  }

  /// Ingest match events (admin function)
  Future<Map<String, dynamic>> ingestEvents(List<Map<String, dynamic>> events) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/ingest/events');

      final body = {
        'events': events,
      };

      final response = await http.post(
        url,
        headers: await _authHeaders,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to ingest events');
    } catch (e) {
      print('Error ingesting events: $e');
      rethrow;
    }
  }

  /// Recompute match points (admin function)
  Future<Map<String, dynamic>> recomputeMatchPoints({
    required String matchId,
    String? season,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/recompute');

      final body = {
        'matchId': matchId,
        if (season != null) 'season': season,
      };

      final response = await http.post(
        url,
        headers: await _authHeaders,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to recompute match points');
    } catch (e) {
      print('Error recomputing match points: $e');
      rethrow;
    }
  }

  /// Update scoring configuration (admin function)
  Future<Map<String, dynamic>> updateScoringConfig({
    required String rulesetId,
    required String season,
    required Map<String, dynamic> config,
    bool isActive = false,
  }) async {
    try {
      final url = Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/config');

      final body = {
        'rulesetId': rulesetId,
        'season': season,
        'config': config,
        'isActive': isActive,
      };

      final response = await http.put(
        url,
        headers: await _authHeaders,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }

      throw Exception('Failed to update scoring configuration');
    } catch (e) {
      print('Error updating scoring configuration: $e');
      rethrow;
    }
  }

  /// Project points locally (client-side calculation)
  int projectPointsLocally({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    final config = ruleset ?? ScoringSystem.defaultConfig;
    return ScoringSystem.projectPoints(stats, position, config);
  }

  /// Score player locally (client-side calculation)
  ScoringResult scorePlayerLocally({
    required PlayerMatchStats stats,
    required String position,
    Map<String, dynamic>? ruleset,
  }) {
    final config = ruleset ?? ScoringSystem.defaultConfig;
    return ScoringSystem.scorePlayer(stats, position, config);
  }
}
