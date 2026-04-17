import '../../models/football/master_reference_model.dart';
import '../../models/football/active_team_model.dart';
import 'admin_api_service.dart';

class MasterDataService {
  final AdminApiService _apiService = AdminApiService();

  /// Sync all English teams into the Master Reference Pool
  Future<Map<String, dynamic>> syncMasterTeams() async {
    return await _apiService.post('/api/admin/master-data/sync/teams', null);
  }

  /// Search for teams in the Master Reference Pool
  Future<List<MasterTeam>> searchMasterTeams(String query) async {
    if (query.length < 2) return [];
    
    final response = await _apiService.get('/api/admin/master-data/teams/search?q=$query');
    
    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'];
      return data.map((json) => MasterTeam.fromJson(json)).toList();
    }
    
    return [];
  }

  /// Get all teams from the Master Reference Pool (for local filtering/search)
  Future<List<MasterTeam>> getAllMasterTeams() async {
    final response = await _apiService.get('/api/admin/master-data/teams');
    
    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'];
      return data.map((json) => MasterTeam.fromJson(json)).toList();
    }
    
    return [];
  }

  /// Search for players in the Master Reference Pool (and API)
  Future<List<MasterPlayer>> searchMasterPlayers(String query, {int? teamId}) async {
    if (query.length < 3) return [];
    
    String url = '/api/admin/master-data/players/search?q=$query';
    if (teamId != null) {
      url += '&teamId=$teamId';
    }
    
    final response = await _apiService.get(url);
    
    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'];
      return data.map((json) => MasterPlayer.fromJson(json)).toList();
    }
    
    return [];
  }

  /// Assign a team from Master Pool to the active season
  Future<Map<String, dynamic>> assignTeamToSeason(int teamId) async {
    return await _apiService.post('/api/admin/active-data/teams', {
      'teamId': teamId,
    });
  }

  /// Remove a team from the active season
  Future<Map<String, dynamic>> removeTeamFromSeason(int teamId) async {
    return await _apiService.delete('/api/admin/active-data/teams/$teamId');
  }

  /// Update active team details (Manual Overlay)
  Future<Map<String, dynamic>> updateTeamDetails(int teamId, Map<String, dynamic> updates) async {
    return await _apiService.patch('/api/admin/active-data/teams/$teamId', updates);
  }

  /// Atomic replacement of an active team with a new one
  Future<Map<String, dynamic>> replaceTeam(int oldTeamId, int newTeamId) async {
    return await _apiService.post('/api/admin/active-data/teams/replace', {
      'oldTeamId': oldTeamId,
      'newTeamId': newTeamId,
    });
  }

  /// Assign a player to a team in the active season
  Future<Map<String, dynamic>> assignPlayerToTeam(int playerId, int teamId, {Map<String, dynamic>? manualData}) async {
    return await _apiService.post('/api/admin/active-data/players', {
      'playerId': playerId,
      'teamId': teamId,
      if (manualData != null) 'manualData': manualData,
    });
  }

  /// Update active player details (Manual Overlay)
  Future<Map<String, dynamic>> updatePlayerDetails(int playerId, Map<String, dynamic> updates) async {
    return await _apiService.patch('/api/admin/active-data/players/$playerId', updates);
  }

  /// Remove a player from the active season
  Future<Map<String, dynamic>> removePlayerFromSeason(int playerId) async {
    return await _apiService.delete('/api/admin/active-data/players/$playerId');
  }

  /// Generic document editor (add/edit/delete fields)
  Future<Map<String, dynamic>> updateDocument({
    required String collection,
    required String id,
    Map<String, dynamic>? updates,
    List<String>? deletions,
  }) async {
    return await _apiService.patch(
      '/api/admin/active-data/$collection/$id/generic',
      {
        'updates': updates ?? {},
        'deletions': deletions ?? [],
      },
    );
  }

  /// Delete a generic document
  Future<Map<String, dynamic>> deleteDocument({
    required String collection,
    required String id,
  }) async {
    return await _apiService.delete('/api/admin/active-data/$collection/$id/generic');
  }

  /// Get fixtures for a specific gameweek
  Future<List<Map<String, dynamic>>> getFixturesByGameweek(int week) async {
    final response = await _apiService.get('/api/admin/active-data/fixtures/gameweek/$week');
    if (response['success'] == true && response['data'] != null) {
      return List<Map<String, dynamic>>.from(response['data']);
    }
    return [];
  }

  /// Get the current season's fixture collection path for schema discovery
  Future<String> getFixturesSchemaPath() async {
    final response = await _apiService.get('/api/admin/active-data/fixtures/schema-path');
    if (response['success'] == true && response['path'] != null) {
      return response['path'];
    }
    return 'fixtures/2025_26/matches'; // Fallback
  }

  /// Learn the doc schema from existing records (Skeleton Discovery)
  Future<Map<String, dynamic>> getCollectionSchema(String path) async {
    final response = await _apiService.get('/api/admin/active-data/$path/schema');
    if (response['success'] == true && response['schema'] != null) {
      return Map<String, dynamic>.from(response['schema']);
    }
    return {};
  }

  /// Get all teams currently in the active season
  Future<List<PremierLeagueTeam>> getActiveSeasonTeams() async {
    final response = await _apiService.get('/api/admin/active-data/teams');
    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'];
      return data.map((json) => PremierLeagueTeam.fromJson(json)).toList();
    }
    return [];
  }
}
