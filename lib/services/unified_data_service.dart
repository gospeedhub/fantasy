import 'package:get/get.dart';
import 'direct_firestore_service.dart';
import 'api_service.dart';
import 'data_source_config_service.dart';
import '../models/premier_league_player_model.dart';
import '../models/premier_league_team_model.dart';
import '../models/user_team_model.dart';

/// Unified Data Service that can switch between API and Direct Firestore
/// This service provides a single interface that automatically uses the configured data source
class UnifiedDataService extends GetxService {
  late final DirectFirestoreService _directFirestoreService;
  late final ApiService _apiService;
  late final DataSourceConfigService _configService;

  @override
  void onInit() {
    super.onInit();

    // Initialize services
    _directFirestoreService = Get.find<DirectFirestoreService>();
    _apiService = Get.find<ApiService>();
    _configService = Get.find<DataSourceConfigService>();

    print(
      '[REFRESHING] UnifiedDataService initialized with ${_configService.dataSourceDisplayName}',
    );
  }

  // ============================================================================
  // USER TEAM METHODS
  // ============================================================================

  /// Get user's fantasy team
  Future<Map<String, dynamic>?> getUserTeam(String userId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getUserTeam(userId);
    } else {
      // Use existing team controller method via API
      try {
        final response = await _apiService.get('/api/teams/user/$userId');
        if (response.success) {
          return response.data;
        }
        return null;
      } catch (e) {
        print('[ERROR] Error fetching user team via API: $e');
        return null;
      }
    }
  }

  /// Watch user team changes in real-time
  Stream<Map<String, dynamic>?>? watchUserTeam(String userId) {
    if (_configService.isUsingFirestore) {
      return _directFirestoreService.watchUserTeam(userId);
    } else {
      // API doesn't support real-time streams
      return null;
    }
  }

  /// Get user profile
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getUserProfile(userId);
    } else {
      // Use existing API endpoint
      try {
        final response = await _apiService.get('/api/users/$userId');
        if (response.success) {
          return response.data;
        }
        return null;
      } catch (e) {
        print('[ERROR] Error fetching user profile via API: $e');
        return null;
      }
    }
  }

  // ============================================================================
  // PLAYER METHODS
  // ============================================================================

  /// Get player by ID
  Future<Map<String, dynamic>?> getPlayer(String playerId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getPlayer(playerId);
    } else {
      // Use existing API service method
      try {
        final response = await _apiService.get('/api/players/$playerId');
        if (response.success) {
          return response.data;
        }
        return null;
      } catch (e) {
        print('[ERROR] Error fetching player via API: $e');
        return null;
      }
    }
  }

  /// Get multiple players
  Future<List<Map<String, dynamic>>> getPlayers(List<String> playerIds) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getPlayers(playerIds);
    } else {
      // Fallback to individual API calls
      final players = <Map<String, dynamic>>[];
      for (final playerId in playerIds) {
        final player = await getPlayer(playerId);
        if (player != null) {
          players.add(player);
        }
      }
      return players;
    }
  }

  /// Get players with statistics
  Future<List<Map<String, dynamic>>> getPlayersWithStats(
    List<String> playerIds,
  ) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getPlayersWithStats(playerIds);
    } else {
      // Use API service with scoring service
      final players = <Map<String, dynamic>>[];
      for (final playerId in playerIds) {
        try {
          final playerResponse = await _apiService.get(
            '/api/players/$playerId',
          );
          final stats = await _apiService.getPlayerStatistics(playerId);

          if (playerResponse.success) {
            players.add({
              ...playerResponse.data,
              'statistics': stats,
              'totalPoints': stats['fantasy']?['pointsTotal'] ?? 0,
            });
          }
        } catch (e) {
          print('[ERROR] Error fetching player with stats via API: $e');
        }
      }
      return players;
    }
  }

  /// Get player statistics
  Future<Map<String, dynamic>?> getPlayerStatistics(String playerId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getPlayerStatistics(playerId);
    } else {
      return await _apiService.getPlayerStatistics(playerId);
    }
  }

  // ============================================================================
  // TEAM METHODS
  // ============================================================================

  /// Get Premier League team
  Future<Map<String, dynamic>?> getTeam(String teamId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getTeam(teamId);
    } else {
      try {
        final response = await _apiService.get('/api/teams/$teamId');
        if (response.success) {
          return response.data;
        }
        return null;
      } catch (e) {
        print('[ERROR] Error fetching team via API: $e');
        return null;
      }
    }
  }

  /// Get all Premier League teams
  Future<List<Map<String, dynamic>>> getAllTeams() async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getAllTeams();
    } else {
      try {
        final response = await _apiService.get('/api/teams');
        if (response.success) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        return [];
      } catch (e) {
        print('[ERROR] Error fetching teams via API: $e');
        return [];
      }
    }
  }

  /// Get team players
  Future<List<Map<String, dynamic>>> getTeamPlayers(String teamId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getTeamPlayers(teamId);
    } else {
      try {
        final response = await _apiService.get('/api/teams/$teamId/players');
        if (response.success) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        return [];
      } catch (e) {
        print('[ERROR] Error fetching team players via API: $e');
        return [];
      }
    }
  }

  /// Get team statistics
  Future<Map<String, dynamic>?> getTeamStatistics(String teamId) async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getTeamStatistics(teamId);
    } else {
      try {
        final response = await _apiService.get('/api/teams/$teamId/stats');
        if (response.success) {
          return response.data;
        }
        return null;
      } catch (e) {
        print('[ERROR] Error fetching team stats via API: $e');
        return null;
      }
    }
  }

  // ============================================================================
  // LEAGUE DATA METHODS
  // ============================================================================

  /// Get league standings
  Future<List<Map<String, dynamic>>> getLeagueStandings() async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getLeagueStandings();
    } else {
      try {
        final response = await _apiService.get('/api/standings');
        if (response.success) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        return [];
      } catch (e) {
        print('[ERROR] Error fetching league standings via API: $e');
        return [];
      }
    }
  }

  /// Get fantasy leaderboard
  Future<List<Map<String, dynamic>>> getFantasyLeaderboard() async {
    if (_configService.isUsingFirestore) {
      return await _directFirestoreService.getFantasyLeaderboard();
    } else {
      try {
        final response = await _apiService.get('/api/leaderboard');
        if (response.success) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        return [];
      } catch (e) {
        print('[ERROR] Error fetching fantasy leaderboard via API: $e');
        return [];
      }
    }
  }

  // ============================================================================
  // CONVERSION METHODS
  // ============================================================================

  /// Convert to PremierLeaguePlayer model
  PremierLeaguePlayer? convertToPremierLeaguePlayer(Map<String, dynamic> playerData) {
    if (_configService.isUsingFirestore) {
      return _directFirestoreService.convertToPremierLeaguePlayer(playerData);
    } else {
      try {
        return PremierLeaguePlayer.fromJson(playerData);
      } catch (e) {
        print('[ERROR] Error converting player data to model: $e');
        return null;
      }
    }
  }

  /// Convert to PremierLeagueTeam model
  PremierLeagueTeam? convertToTeamModel(Map<String, dynamic> teamData) {
    if (_configService.isUsingFirestore) {
      return _directFirestoreService.convertToTeamModel(teamData);
    } else {
      try {
        return PremierLeagueTeam.fromJson(teamData);
      } catch (e) {
        print('[ERROR] Error converting team data to model: $e');
        return null;
      }
    }
  }

  /// Convert to UserTeam model
  UserTeam? convertToUserTeamModel(Map<String, dynamic> teamData) {
    if (_configService.isUsingFirestore) {
      return _directFirestoreService.convertToUserTeamModel(teamData);
    } else {
      try {
        return UserTeam.fromJson(teamData);
      } catch (e) {
        print('[ERROR] Error converting user team data to model: $e');
        return null;
      }
    }
  }

  // ============================================================================
  // UTILITY METHODS
  // ============================================================================

  /// Get current data source info
  Map<String, String> get dataSourceInfo => _configService.dataSourceInfo;

  /// Switch data source
  void switchDataSource() {
    _configService.toggleDataSource();
    print(
      '[REFRESHING] UnifiedDataService: Switched to ${_configService.dataSourceDisplayName}',
    );
  }

  /// Clear caches (only applies to Firestore)
  void clearCache() {
    if (_configService.isUsingFirestore) {
      _directFirestoreService.clearCache();
    }
  }

  /// Check if real-time updates are available
  bool get supportsRealTimeUpdates => _configService.isUsingFirestore;

  /// Get performance metrics
  Map<String, dynamic> get performanceMetrics {
    return {
      'dataSource': _configService.dataSourceDisplayName,
      'supportsRealTime': supportsRealTimeUpdates,
      'supportsBatchOperations': _configService.isUsingFirestore,
      'cacheEnabled': _configService.isUsingFirestore,
      'estimatedLatency': _configService.isUsingFirestore ? 'Low' : 'Medium',
    };
  }
}
