import '../models/league_model.dart';
import '../models/user_team_model.dart';
import '../services/api_service.dart';

/// Unified LeagueService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class LeagueService {
  static final ApiService _apiService = ApiService();
  
  // Create league
  Future<League> createLeague({
    required String name,
    required String description,
    required bool isPublic,
    int maxParticipants = 20,
  }) async {
    return await _apiService.createLeague(
      name: name,
      description: description,
      isPublic: isPublic,
      maxParticipants: maxParticipants,
    );
  }

  // Join league by invite code
  Future<League> joinLeagueByCode(String inviteCode) async {
    return await _apiService.joinLeagueByCode(inviteCode);
  }

  // Get user's leagues
  Future<List<League>> getUserLeagues() async {
    return await _apiService.getUserLeagues();
  }

  // Get league details
  Future<League> getLeague(String leagueId) async {
    return await _apiService.getLeague(leagueId);
  }

  // Create team in league
  Future<UserTeam> createLeagueTeam(String leagueId, Map<String, dynamic> teamData) async {
    return await _apiService.createLeagueTeam(leagueId, teamData);
  }

  // Get user's team in league
  Future<UserTeam> getLeagueTeam(String leagueId) async {
    return await _apiService.getLeagueTeam(leagueId);
  }

  // Get all teams in league
  Future<List<UserTeam>> getLeagueTeams(String leagueId) async {
    return await _apiService.getLeagueTeams(leagueId);
  }

  // Update league status
  Future<League> updateLeagueStatus(String leagueId, String status) async {
    return await _apiService.updateLeagueStatus(leagueId, status);
  }

  // Delete league
  Future<void> deleteLeague(String leagueId) async {
    return await _apiService.deleteLeague(leagueId);
  }

  // Get user team in league (alias for getLeagueTeam)
  Future<UserTeam> getUserTeam(String leagueId) async {
    return await _apiService.getLeagueTeam(leagueId);
  }

  // Save user team in league (alias for createLeagueTeam)
  Future<UserTeam> saveUserTeam(String leagueId, UserTeam teamData) async {
    final teamMap = {
      'userId': teamData.userId,
      'leagueId': teamData.leagueId,
      'teamName': teamData.teamName,
      'formation': teamData.formation,
      'selectedPlayers': teamData.selectedPlayers,
      'substitutes': teamData.substitutes,
      'captain': teamData.captain,
      'viceCaptain': teamData.viceCaptain,
      'totalTeamValue': teamData.totalTeamValue,
      'remainingBudget': teamData.remainingBudget,
      'lastUpdatedAt': teamData.lastUpdatedAt?.toIso8601String(),
      'isComplete': teamData.isComplete,
    };
    return await _apiService.createLeagueTeam(leagueId, teamMap);
  }

  // Delete user team from league
  Future<bool> deleteUserTeam(String leagueId) async {
    try {
      await _apiService.deleteUserTeam(leagueId);
      return true;
    } catch (e) {
      print('Error deleting user team: $e');
      return false;
    }
  }

  // Save general fantasy team (without league ID)
  Future<UserTeam?> saveGeneralFantasyTeam(UserTeam teamData) async {
    try {
      // Properly serialize the formation object
      final formationData = teamData.formation.toJson();
      
      final teamMap = {
        'userId': teamData.userId,
        'leagueId': teamData.leagueId, // Can be null for general fantasy teams
        'teamName': teamData.teamName,
        'formation': formationData, // Use the serialized formation
        'selectedPlayers': teamData.selectedPlayers,
        'substitutes': teamData.substitutes,
        'captain': teamData.captain,
        'viceCaptain': teamData.viceCaptain,
        'totalTeamValue': teamData.totalTeamValue,
        'remainingBudget': teamData.remainingBudget,
        'lastUpdatedAt': teamData.lastUpdatedAt?.toIso8601String(),
        'isComplete': teamData.isComplete,
      };
      
      print('Sending team data to API: ${teamMap.toString()}');
      final data = await _apiService.saveGeneralFantasyTeam(teamMap);
      print('Received response from API: ${data.toString()}');
      return UserTeam.fromJson(data);
    } catch (e) {
      print('Error saving general fantasy team: $e');
      return null;
    }
  }

  // Get general fantasy team
  Future<UserTeam?> getGeneralFantasyTeam() async {
    try {
      final data = await _apiService.getGeneralFantasyTeam();
      return UserTeam.fromJson(data);
    } catch (e) {
      print('Error getting general fantasy team: $e');
      return null;
    }
  }

  // Delete general fantasy team
  Future<bool> deleteGeneralFantasyTeam() async {
    try {
      await _apiService.deleteGeneralFantasyTeam();
      return true;
    } catch (e) {
      print('Error deleting general fantasy team: $e');
      return false;
    }
  }

  // Get league details (alias for getLeague)
  Future<League> getLeagueDetails(String leagueId) async {
    return await _apiService.getLeague(leagueId);
  }
}
