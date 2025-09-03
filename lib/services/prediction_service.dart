import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../models/prediction_model.dart';
import '../utils/network_config.dart';

class PredictionService {
  static const String _baseUrl = '/api/predictions';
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

  // Season Winner Prediction Methods

  /// Create a season winner prediction
  Future<SeasonWinnerPrediction> createSeasonWinnerPrediction({
    required String leagueId,
    required String predictedTeamId,
    required String predictedTeamName,
    required String reason,
  }) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/season-winner';
      final headers = await _authHeaders;
      
      final requestBody = {
        'leagueId': leagueId,
        'predictedTeamId': predictedTeamId,
        'predictedTeamName': predictedTeamName,
        'reason': reason,
      };
      
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return SeasonWinnerPrediction.fromJson(data['data']);
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to create season winner prediction'}');
      }
    } catch (e) {
      throw Exception('Failed to create season winner prediction: $e');
    }
  }

  /// Get user's season winner prediction for a league
  Future<SeasonWinnerPrediction?> getSeasonWinnerPrediction(String leagueId) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/season-winner/$leagueId';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] != null 
              ? SeasonWinnerPrediction.fromJson(data['data'])
              : null;
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get season winner prediction'}');
      }
    } catch (e) {
      throw Exception('Failed to get season winner prediction: $e');
    }
  }

  /// Get all season winner predictions for a league
  Future<List<SeasonWinnerPrediction>> getSeasonWinnerPredictionsByLeague(String leagueId) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/season-winner/league/$leagueId';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> predictionsData = data['data'];
          return predictionsData.map((json) => SeasonWinnerPrediction.fromJson(json)).toList();
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get season winner predictions'}');
      }
    } catch (e) {
      throw Exception('Failed to get season winner predictions: $e');
    }
  }

  // Weekly Match Prediction Methods

  /// Create a weekly match prediction
  Future<WeeklyMatchPrediction> createWeeklyMatchPrediction({
    required String leagueId,
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required String reason,
    required DateTime matchKickoff,
  }) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/weekly-match';
      final headers = await _authHeaders;
      
      final requestBody = {
        'leagueId': leagueId,
        'matchId': matchId,
        'homeTeamId': homeTeamId,
        'homeTeamName': homeTeamName,
        'awayTeamId': awayTeamId,
        'awayTeamName': awayTeamName,
        'predictedResult': predictedResult,
        'predictedHomeScore': predictedHomeScore,
        'predictedAwayScore': predictedAwayScore,
        'reason': reason,
        'matchKickoff': matchKickoff.toIso8601String(),
      };
      
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return WeeklyMatchPrediction.fromJson(data['data']);
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to create weekly match prediction'}');
      }
    } catch (e) {
      throw Exception('Failed to create weekly match prediction: $e');
    }
  }

  /// Get user's weekly match prediction for a specific match
  Future<WeeklyMatchPrediction?> getWeeklyMatchPrediction(String matchId) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/weekly-match/$matchId';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] != null 
              ? WeeklyMatchPrediction.fromJson(data['data'])
              : null;
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get weekly match prediction'}');
      }
    } catch (e) {
      throw Exception('Failed to get weekly match prediction: $e');
    }
  }

  /// Get all weekly match predictions for a league
  Future<List<WeeklyMatchPrediction>> getWeeklyMatchPredictionsByLeague(String leagueId, {int? gameweek}) async {
    try {
      final queryParams = gameweek != null ? '?gameweek=$gameweek' : '';
      final url = '${NetworkConfig.backendUrl}$_baseUrl/weekly-match/league/$leagueId$queryParams';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> predictionsData = data['data'];
          return predictionsData.map((json) => WeeklyMatchPrediction.fromJson(json)).toList();
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get weekly match predictions'}');
      }
    } catch (e) {
      throw Exception('Failed to get weekly match predictions: $e');
    }
  }

  /// Get upcoming matches for prediction
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPrediction(String leagueId, {int limit = 10}) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/upcoming-matches/$leagueId?limit=$limit';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> matchesData = data['data'];
          return matchesData.map((json) => Map<String, dynamic>.from(json)).toList();
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get upcoming matches'}');
      }
    } catch (e) {
      throw Exception('Failed to get upcoming matches: $e');
    }
  }

  // Prediction Stats Methods

  /// Get user's prediction stats for a league
  Future<PredictionStats> getPredictionStats(String leagueId) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/stats/$leagueId';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return PredictionStats.fromJson(data['data']);
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get prediction stats'}');
      }
    } catch (e) {
      throw Exception('Failed to get prediction stats: $e');
    }
  }

  /// Get league prediction leaderboard
  Future<List<PredictionStats>> getLeaguePredictionLeaderboard(String leagueId) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/leaderboard/$leagueId';
      final headers = await _authHeaders;
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> leaderboardData = data['data'];
          return leaderboardData.map((json) => PredictionStats.fromJson(json)).toList();
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to get prediction leaderboard'}');
      }
    } catch (e) {
      throw Exception('Failed to get prediction leaderboard: $e');
    }
  }
}
