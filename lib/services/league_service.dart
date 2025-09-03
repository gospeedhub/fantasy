import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../models/league_model.dart';
import '../models/user_team_model.dart';
import '../utils/network_config.dart';

class LeagueService {
  static const String _baseUrl = '/api/leagues';
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<Map<String, String>> get _authHeaders async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');
    
    print('👤 Frontend: Current user: ${user.uid}');
    print('👤 Frontend: User email: ${user.email}');
    
    final token = await user.getIdToken();
    print('🔑 Frontend: Got Firebase token: ${token?.substring(0, 20)}...');
    
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
    
    print('🔑 Frontend: Final headers: $headers');
    return headers;
  }
  
  // Create league
  Future<League> createLeague({
    required String name,
    required String description,
    required bool isPublic,
    int maxParticipants = 20,
  }) async {
    try {
      final url = '${NetworkConfig.backendUrl}$_baseUrl/create';
      print('🌐 Frontend: Making request to: $url');
      print('🌐 Frontend: NetworkConfig.backendUrl: ${NetworkConfig.backendUrl}');
      print('🌐 Frontend: _baseUrl: $_baseUrl');
      
      final headers = await _authHeaders;
      print('🔑 Frontend: Auth headers: ${headers.keys}');
      
      final requestBody = {
        'name': name,
        'description': description,
        'isPublic': isPublic,
        'maxParticipants': maxParticipants,
      };
      print('📤 Frontend: Request body: $requestBody');
      
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(requestBody),
      );
      
      print('📥 Frontend: Response status: ${response.statusCode}');
      print('📥 Frontend: Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return League.fromJson(data['data']);
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to create league'}');
      }
    } catch (e) {
      throw Exception('Failed to create league: $e');
    }
  }

  // Join league by invite code
  Future<League> joinLeagueByCode(String inviteCode) async {
    try {
      final headers = await _authHeaders;
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/join'),
        headers: headers,
        body: jsonEncode({'inviteCode': inviteCode}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return League.fromJson(data['data']);
        } else {
          throw Exception('Backend error: ${data['error'] ?? 'Unknown error'}');
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception('HTTP ${response.statusCode}: ${errorData['error'] ?? 'Failed to join league'}');
      }
    } catch (e) {
      throw Exception('Failed to join league: $e');
    }
  }

  // Get user's leagues
  Future<List<League>> getUserLeagues() async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/my-leagues'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return (data['data'] as List)
              .map((league) => League.fromJson(league))
              .toList();
        }
      }
      
      throw Exception('Failed to fetch leagues');
    } catch (e) {
      throw Exception('Failed to fetch leagues: $e');
    }
  }

  // Get league details
  Future<Map<String, dynamic>> getLeagueDetails(String leagueId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }
      
      throw Exception('Failed to fetch league details');
    } catch (e) {
      throw Exception('Failed to fetch league details: $e');
    }
  }

  // Save user team
  Future<UserTeam> saveUserTeam(String leagueId, UserTeam teamData) async {
    try {
      final headers = await _authHeaders;
      final response = await http.post(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId/team'),
        headers: headers,
        body: jsonEncode(teamData.toJson()),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return UserTeam.fromJson(data['data']);
        }
      }
      
      throw Exception('Failed to save team');
    } catch (e) {
      throw Exception('Failed to save team: $e');
    }
  }

  // Get user team
  Future<UserTeam?> getUserTeam(String leagueId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId/team'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return UserTeam.fromJson(data['data']);
        }
      }
      
      return null;
    } catch (e) {
      throw Exception('Failed to fetch team: $e');
    }
  }

  // Update league status
  Future<void> updateLeagueStatus(String leagueId, String status) async {
    try {
      final headers = await _authHeaders;
      final response = await http.patch(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId/status'),
        headers: headers,
        body: jsonEncode({'status': status}),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to update league status');
      }
    } catch (e) {
      throw Exception('Failed to update league status: $e');
    }
  }

  // Delete league
  Future<void> deleteLeague(String leagueId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.delete(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId'),
        headers: headers,
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to delete league');
      }
    } catch (e) {
      throw Exception('Failed to delete league: $e');
    }
  }

  // Get league teams (for admin/owner)
  Future<List<UserTeam>> getLeagueTeams(String leagueId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/$leagueId/teams'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return (data['data'] as List)
              .map((team) => UserTeam.fromJson(team))
              .toList();
        }
      }
      
      throw Exception('Failed to fetch league teams');
    } catch (e) {
      throw Exception('Failed to fetch league teams: $e');
    }
  }
}
