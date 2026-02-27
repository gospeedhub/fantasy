import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';
import '../services/api_service.dart';
import '../utils/network_config.dart';
import 'api_football_config_service.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Enhanced PremierLeagueService that can switch between API-Football and mock data
/// This maintains backward compatibility while adding real data capabilities
class EnhancedPremierLeagueService {
  static final ApiService _apiService = ApiService();

  /// Initialize the service with API-Football configuration
  static Future<void> initialize() async {
    try {
      await ApiFootballConfigService.initialize();
      print(
        '[REFRESHING] EnhancedPremierLeagueService: Initialized with API-Football configuration',
      );
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to initialize: $e');
    }
  }

  /// Toggle between real data and mock data
  static Future<void> toggleDataSource() async {
    try {
      await ApiFootballConfigService.toggleDataSource();
      print('[REFRESHING] EnhancedPremierLeagueService: Switched data source');
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to toggle data source: $e',
      );
    }
  }

  /// Get current data source status
  static Map<String, dynamic> getDataSourceInfo() {
    return ApiFootballConfigService.getConfigInfo();
  }

  /// Make backend API request for API-Football data
  Future<Map<String, dynamic>> _makeBackendRequest(
    String endpoint, {
    Map<String, String>? queryParams,
    String basePath = '/api/api-football',
  }) async {
    try {
      final baseUrl =
          NetworkConfig.backendUrl; // Use NetworkConfig for production URL
      final uri = Uri.parse('$baseUrl$basePath$endpoint');
      final uriWithParams = queryParams != null
          ? uri.replace(queryParameters: queryParams)
          : uri;

      print(
        '[REFRESHING] EnhancedPremierLeagueService: Making backend request to $basePath$endpoint',
      );

      final response = await http
          .get(uriWithParams, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print(
          '[SUCCESS] EnhancedPremierLeagueService: Backend request successful',
        );

        // Update last sync time
        await ApiFootballConfigService.updateLastSync();

        return data;
      } else {
        throw Exception(
          'Backend request failed with status ${response.statusCode}',
        );
      }
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Backend request failed: $e');
      throw Exception('Failed to fetch data from backend: $e');
    }
  }

  /// Get all Premier League teams
  Future<List<PremierLeagueTeam>> getAllTeams() async {
    print('[DEBUG] EnhancedPremierLeagueService: getAllTeams() called');
    print(
      '[DEBUG] EnhancedPremierLeagueService: useRealData = ${ApiFootballConfigService.useRealData}',
    );

    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching teams from backend...',
        );
        final data = await _makeBackendRequest(
          '/teams',
          queryParams: {
            'leagueId':
                '39', // Premier League ID - kept for compatibility though likely ignored by internal API
            'season': '2024',
          },
          basePath: '/api/premier-league',
        );

        print(
          '[DEBUG] EnhancedPremierLeagueService: Backend response received: ${data.toString().substring(0, 200)}...',
        );

        print('[DEBUG] Keys in data: ${data.keys.toList()}');
        print('[DEBUG] data["data"] type: ${data['data']?.runtimeType}');
        final responseList = data['response'] ?? data['data'];

        if (responseList != null) {
          final teamsList = responseList as List;
          final teams = teamsList.map((teamData) {
            // OPTION 1: Flat format (from UnifiedDataService/Firestore)
            if (teamData is Map &&
                teamData.containsKey('id') &&
                teamData['id'] != null) {
              return PremierLeagueTeam.fromJson(
                Map<String, dynamic>.from(teamData),
              );
            }

            // OPTION 2: Raw API-Football structure (nested)
            final team = teamData['team'] ?? {};
            final venue = teamData['venue'] ?? {};

            return PremierLeagueTeam(
              id: team['id']?.toString() ?? '0',
              name: team['name'] ?? '',
              shortName:
                  team['code'] ??
                  team['name']?.toString().substring(0, 3).toUpperCase() ??
                  '',
              fullName: team['name'] ?? '',
              city: venue['city'] ?? '',
              stadium: venue['name'] ?? '',
              founded: team['founded']?.toString() ?? '0',
              logoUrl: team['logo'] ?? '',
              crestUrl: team['logo'] ?? '',
              primaryColor:
                  team['primaryColor'] ??
                  team['primary_color'] ??
                  teamData['primaryColor'] ??
                  teamData['primary_color'] ??
                  '#1e40af',
              secondaryColor:
                  team['secondaryColor'] ??
                  team['secondary_color'] ??
                  teamData['secondaryColor'] ??
                  teamData['secondary_color'] ??
                  '#ffffff',
              leaguePosition: 0,
              points: 0,
              gamesPlayed: 0,
              wins: 0,
              draws: 0,
              losses: 0,
              goalsFor: 0,
              goalsAgainst: 0,
              goalDifference: 0,
              manager: 'Unknown',
              website: team['website'] ?? '',
            );
          }).toList();

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched ${teams.length} teams from API-Football',
          );
          return teams;
        } else {
          print(
            '[ERROR] EnhancedPremierLeagueService: No teams data in API response',
          );
          throw Exception('No teams data in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch teams from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockTeams();
        throw Exception('Failed to fetch teams: $e');
      }
    } else {
      print(
        '[REFRESHING] EnhancedPremierLeagueService: useRealData is false, using mock data',
      );
      return await _getMockTeams();
    }
  }

  /// Get mock teams (fallback)
  Future<List<PremierLeagueTeam>> _getMockTeams() async {
    try {
      final response = await _apiService.getMockTeams();
      return response.map((team) => PremierLeagueTeam.fromJson(team)).toList();
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock teams: $e',
      );
      throw Exception(
        'Failed to fetch teams from both API-Football and mock data: $e',
      );
    }
  }

  /// Get team by ID
  Future<PremierLeagueTeam> getTeamById(String teamId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching team $teamId from backend...',
        );
        final data = await _makeBackendRequest(
          '/teams',
          queryParams: {'teamId': teamId},
          basePath:
              '/api/premier-league', // IMPORTANT: Branded colors are in this base path
        );

        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final teamData = (data['response'] as List).first;

          // OPTION 1: Flat format (from UnifiedDataService/Firestore)
          if (teamData is Map &&
              teamData.containsKey('id') &&
              teamData['id'] != null) {
            return PremierLeagueTeam.fromJson(
              Map<String, dynamic>.from(teamData),
            );
          }

          // OPTION 2: Raw API-Football structure (nested)
          final team = teamData['team'] ?? {};
          final venue = teamData['venue'] ?? {};

          final teamModel = PremierLeagueTeam(
            id: team['id']?.toString() ?? teamId,
            name: team['name'] ?? '',
            shortName:
                team['code'] ??
                team['name']?.toString().substring(0, 3).toUpperCase() ??
                '',
            fullName: team['name'] ?? '',
            city: venue['city'] ?? '',
            stadium: venue['name'] ?? '',
            founded: team['founded']?.toString() ?? '0',
            logoUrl: team['logo'] ?? '',
            crestUrl: team['logo'] ?? '',
            primaryColor:
                team['primaryColor'] ??
                team['primary_color'] ??
                teamData['primaryColor'] ??
                teamData['primary_color'] ??
                '#1e40af',
            secondaryColor:
                team['secondaryColor'] ??
                team['secondary_color'] ??
                teamData['secondaryColor'] ??
                teamData['secondary_color'] ??
                '#ffffff',
            leaguePosition: 0,
            points: 0,
            gamesPlayed: 0,
            wins: 0,
            draws: 0,
            losses: 0,
            goalsFor: 0,
            goalsAgainst: 0,
            goalDifference: 0,
            manager: 'Unknown',
            website: team['website'] ?? '',
          );

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched team ${teamModel.name} from API-Football',
          );
          return teamModel;
        } else {
          throw Exception('Team not found in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch team from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockTeamById(teamId);
        throw Exception('Failed to fetch team: $e');
      }
    } else {
      return await _getMockTeamById(teamId);
    }
  }

  /// Get mock team by ID (fallback)
  Future<PremierLeagueTeam> _getMockTeamById(String teamId) async {
    try {
      final response = await _apiService.getMockTeam(int.parse(teamId));
      return PremierLeagueTeam.fromJson(response);
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team: $e',
      );
      throw Exception(
        'Failed to fetch team from both API-Football and mock data: $e',
      );
    }
  }

  /// Get team players
  Future<List<PremierLeaguePlayer>> getTeamPlayers(String teamId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching players for team $teamId from backend...',
        );
        final data = await _makeBackendRequest(
          '/players',
          queryParams: {'teamId': teamId, 'season': '2024'},
          basePath: '/api/premier-league',
        );

        final responseList = data['response'] ?? data['data'];

        if (responseList != null) {
          final playersList = responseList as List;
          final players = playersList.map((playerData) {
            // OPTION 1: Flat format (from UnifiedDataService/Firestore)
            if (playerData is Map &&
                playerData.containsKey('id') &&
                playerData['id'] != null) {
              return PremierLeaguePlayer.fromJson(
                Map<String, dynamic>.from(playerData),
              );
            }

            // OPTION 2: Raw API-Football structure (nested)
            final player = playerData['player'] ?? {};
            final statistics = playerData['statistics']?.isNotEmpty == true
                ? playerData['statistics'][0]
                : {};

            return PremierLeaguePlayer(
              id: player['id']?.toString() ?? '0',
              name: player['name'] ?? '',
              teamId: teamId,
              teamShortName:
                  statistics?['team']?['name']
                      ?.toString()
                      .substring(0, 3)
                      .toUpperCase() ??
                  '',
              position: _mapPosition(statistics?['games']?['position']),
              age: player['age'] ?? 0,
              nationality: player['nationality'] ?? '',
              price: _estimateMarketValue(statistics).toDouble(),
              photoUrl: player['photo'] ?? '',
              teamName: statistics?['team']?['name'] ?? '',
              imageUrl: player['photo'] ?? '',
              points: 0,
              stats: _extractPlayerStats(statistics),
            );
          }).toList();

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched ${players.length} players from API-Football',
          );
          return players;
        } else {
          throw Exception('No players data in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch players from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockTeamPlayers(teamId);
        throw Exception('Failed to fetch players: $e');
      }
    } else {
      return await _getMockTeamPlayers(teamId);
    }
  }

  /// Get mock team players (fallback)
  Future<List<PremierLeaguePlayer>> _getMockTeamPlayers(String teamId) async {
    try {
      print(
        '[REFRESHING] EnhancedPremierLeagueService: Fetching mock players for team $teamId...',
      );

      // First, get all players since there's a team ID mismatch between teams.json and players.json
      final response = await _apiService.getMockPlayers();
      final allPlayers = response
          .map((player) => PremierLeaguePlayer.fromJson(player))
          .toList();

      // Get team data to find the correct team name
      final teamsResponse = await _apiService.getMockTeams();
      final teams = teamsResponse
          .map((team) => PremierLeagueTeam.fromJson(team))
          .toList();

      // Find the team by ID
      final selectedTeam = teams.firstWhere(
        (team) => team.id == teamId,
        orElse: () => throw Exception('Team with ID $teamId not found'),
      );

      print(
        '[INFO] EnhancedPremierLeagueService: Found team ${selectedTeam.name} (ID: $teamId)',
      );

      // Filter players by team name since team IDs don't match between teams.json and players.json
      final filteredPlayers = allPlayers
          .where(
            (player) =>
                player.teamName.toLowerCase() ==
                selectedTeam.name.toLowerCase(),
          )
          .toList();

      print(
        '[SUCCESS] EnhancedPremierLeagueService: Fetched ${filteredPlayers.length} mock players for team ${selectedTeam.name} (ID: $teamId)',
      );
      return filteredPlayers;
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team players for team $teamId: $e',
      );
      // Final fallback - return empty list if everything fails
      print(
        '[WARNING] EnhancedPremierLeagueService: Returning empty player list for team $teamId',
      );
      return [];
    }
  }

  /// Get ALL players from ALL teams (for team builder)
  Future<List<PremierLeaguePlayer>> getAllPlayers() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching all players from API-Football...',
        );
        // Get all teams first
        final teams = await getAllTeams();
        List<PremierLeaguePlayer> allPlayers = [];

        // Fetch players from each team (this will use many API calls)
        for (final team in teams) {
          try {
            final teamPlayers = await getTeamPlayers(team.id);
            final updatedPlayers = teamPlayers.map((player) {
              return player.copyWith(
                teamId: team.id,
                teamShortName: team.shortName,
                teamName: team.name,
              );
            }).toList();

            allPlayers.addAll(updatedPlayers);
          } catch (e) {
            print(
              '[ERROR] EnhancedPremierLeagueService: Failed to fetch players for team ${team.name}: $e',
            );
            // Continue with other teams
          }
        }

        print(
          '[SUCCESS] EnhancedPremierLeagueService: Fetched ${allPlayers.length} total players from API-Football',
        );
        return allPlayers;
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch all players from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockAllPlayers();
        throw Exception('Failed to fetch all players: $e');
      }
    } else {
      return await _getMockAllPlayers();
    }
  }

  /// Get mock all players (fallback)
  Future<List<PremierLeaguePlayer>> _getMockAllPlayers() async {
    try {
      final response = await _apiService.getMockPlayers();
      return response
          .map((player) => PremierLeaguePlayer.fromJson(player))
          .toList();
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock all players: $e',
      );
      throw Exception(
        'Failed to fetch all players from both API-Football and mock data: $e',
      );
    }
  }

  /// Get player details with statistics
  Future<PremierLeaguePlayer> getPlayerDetails(String playerId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching player details for $playerId from backend...',
        );
        final data = await _makeBackendRequest(
          '/players/$playerId/statistics',
          queryParams: {'season': '2024'},
        );

        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final playerData = (data['response'] as List).first;

          // OPTION 1: Flat format (from UnifiedDataService/Firestore)
          if (playerData is Map &&
              playerData.containsKey('id') &&
              playerData['id'] != null) {
            return PremierLeaguePlayer.fromJson(
              Map<String, dynamic>.from(playerData),
            );
          }

          // OPTION 2: Raw API-Football structure (nested)
          final player = playerData['player'] ?? {};
          final statistics = playerData['statistics']?.isNotEmpty == true
              ? playerData['statistics'][0]
              : {};

          final playerModel = PremierLeaguePlayer(
            id: player['id']?.toString() ?? playerId,
            name: player['name'] ?? '',
            teamId: statistics?['team']?['id']?.toString() ?? '0',
            teamShortName:
                statistics?['team']?['name']
                    ?.toString()
                    .substring(0, 3)
                    .toUpperCase() ??
                '',
            position: _mapPosition(statistics?['games']?['position']),
            age: player['age'] ?? 0,
            nationality: player['nationality'] ?? '',
            price: _estimateMarketValue(statistics).toDouble(),
            photoUrl: player['photo'] ?? '',
            teamName: statistics?['team']?['name'] ?? 'Unknown',
            imageUrl: player['photo'] ?? '',
            points: 0,
            stats: _extractPlayerStats(statistics),
          );

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched player details for ${playerModel.name} from API-Football',
          );
          return playerModel;
        } else {
          print(
            '[WARNING] EnhancedPremierLeagueService: Player $playerId not found in API-Football data',
          );
          return await _getMockPlayerDetails(playerId);
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch player details from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockPlayerDetails(playerId);
        throw Exception('Failed to fetch player details: $e');
      }
    } else {
      return await _getMockPlayerDetails(playerId);
    }
  }

  /// Get mock player details (fallback)
  Future<PremierLeaguePlayer> _getMockPlayerDetails(String playerId) async {
    try {
      final response = await _apiService.getMockPlayer(int.parse(playerId));
      return PremierLeaguePlayer.fromJson(response);
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock player details for $playerId: $e',
      );
      // Return a default player if not found in mock data
      return PremierLeaguePlayer(
        id: playerId,
        name: 'Unknown Player',
        teamId: '0',
        teamShortName: '',
        position: 'Unknown',
        age: 0,
        nationality: 'Unknown',
        price: 0.0,
        photoUrl: '',
        teamName: 'Unknown Team',
        imageUrl: '',
        points: 0,
        stats: {
          'goals': 0,
          'assists': 0,
          'minutesPlayed': 0,
          'shotsOnTarget': 0,
          'keyPasses': 0,
          'cleanSheets': 0,
          'tackles': 0,
          'blocks': 0,
          'interceptions': 0,
          'clearances': 0,
          'saves': 0,
          'penaltySaves': 0,
          'goalsAgainst': 0,
          'yellowCards': 0,
          'redCards': 0,
        },
      );
    }
  }

  /// Get team statistics
  Future<Map<String, dynamic>> getTeamStats(String teamId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching team stats for $teamId from backend...',
        );
        final data = await _makeBackendRequest(
          '/standings',
          queryParams: {'leagueId': '39', 'season': '2024'},
        );

        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          // Find the team in standings
          final standings = data['response'] as List;

          final teamStanding = standings.firstWhere(
            (standing) {
              if (standing is! Map) return false;
              // OPTION 1: Flat format (already processed stats)
              if (standing['teamId'] != null) {
                return standing['teamId'].toString() == teamId;
              }
              // OPTION 2: Flat format with 'id' (processed team)
              if (standing['id'] != null) {
                return standing['id'].toString() == teamId;
              }
              // OPTION 3: Nested format (raw API)
              if (standing['team'] != null && standing['team'] is Map) {
                return standing['team']['id']?.toString() == teamId;
              }
              return false;
            },
            orElse: () =>
                standings.first, // Fallback to first team if not found
          );

          // If it's already a flat stats/team object with required fields
          if (teamStanding is Map &&
              (teamStanding['leaguePosition'] != null ||
                  teamStanding['points'] != null)) {
            return Map<String, dynamic>.from(teamStanding);
          }

          if (teamStanding is Map && teamStanding['rank'] != null) {
            // Handle standings object specifically
            return {
              'leaguePosition': teamStanding['rank'] ?? 0,
              'points': teamStanding['points'] ?? 0,
              'gamesPlayed': teamStanding['all']?['played'] ?? 0,
              'wins': teamStanding['all']?['win'] ?? 0,
              'draws': teamStanding['all']?['draw'] ?? 0,
              'losses': teamStanding['all']?['lose'] ?? 0,
              'goalsFor': teamStanding['all']?['goals']?['for'] ?? 0,
              'goalsAgainst': teamStanding['all']?['goals']?['against'] ?? 0,
              'goalDifference': teamStanding['goalsDiff'] ?? 0,
              'form': teamStanding['form'] ?? '',
              'cleanSheets': 0,
              'failedToScore': 0,
              'biggestWin': '',
              'biggestLoss': '',
            };
          }

          final leagueData = teamStanding is Map
              ? teamStanding['league']
              : null;

          final teamStats = {
            'leaguePosition': leagueData?['rank'] ?? 0,
            'points': leagueData?['points'] ?? 0,
            'gamesPlayed': leagueData?['played'] ?? 0,
            'wins': leagueData?['win'] ?? 0,
            'draws': leagueData?['draw'] ?? 0,
            'losses': leagueData?['lose'] ?? 0,
            'goalsFor': leagueData?['goals']?['for'] ?? 0,
            'goalsAgainst': leagueData?['goals']?['against'] ?? 0,
            'goalDifference': leagueData?['goals']?['diff'] ?? 0,
            'form': leagueData?['form'] ?? '',
            'cleanSheets': 0, // Not available in standings endpoint
            'failedToScore': 0, // Not available in standings endpoint
            'biggestWin': '', // Not available in standings endpoint
            'biggestLoss': '', // Not available in standings endpoint
          };

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched team stats from API-Football',
          );
          return teamStats;
        } else {
          throw Exception('No team stats data in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch team stats from API-Football: $e',
        );
        // print(
        //   '[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...',
        // );
        // return await _getMockTeamStats(teamId);
        throw Exception('Failed to fetch team stats: $e');
      }
    } else {
      return await _getMockTeamStats(teamId);
    }
  }

  /// Get mock team stats (fallback)
  Future<Map<String, dynamic>> _getMockTeamStats(String teamId) async {
    try {
      final standings = await _apiService.getMockStandings();
      // Return first team's stats as a map
      if (standings.isNotEmpty) {
        return standings.first;
      }
      return {};
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team stats: $e',
      );
      throw Exception(
        'Failed to fetch team stats from both API-Football and mock data: $e',
      );
    }
  }

  /// Get league table
  Future<List<Map<String, dynamic>>> getLeagueTable() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching league table from backend...',
        );
        final data = await _makeBackendRequest(
          '/standings',
          queryParams: {'leagueId': '39', 'season': '2024'},
        );

        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final responseList = data['response'] as List;

          // OPTION 1: Check if response is already processed standings (list of flat objects)
          if (responseList.isNotEmpty &&
              responseList.first is Map &&
              (responseList.first['teamId'] != null ||
                  responseList.first['teamName'] != null)) {
            return responseList
                .map((team) => Map<String, dynamic>.from(team as Map))
                .toList();
          }

          // OPTION 2: Handle nested API structure (raw API response)
          try {
            final leagueObj = responseList.first['league'];
            final standingsList = leagueObj != null
                ? leagueObj['standings'][0]
                : [];

            final leagueTable = (standingsList as List).map((teamData) {
              final team = teamData['team'] ?? {};
              final allStats = teamData['all'] ?? {};
              final goals = allStats['goals'] ?? {};

              return {
                'position': teamData['rank'] ?? 0,
                'teamId': team['id']?.toString() ?? '0',
                'teamName': team['name'] ?? 'Unknown',
                'teamLogoUrl': team['logo'] ?? '',
                'points': teamData['points'] ?? 0,
                'gamesPlayed': allStats['played'] ?? 0,
                'wins': allStats['win'] ?? 0,
                'draws': allStats['draw'] ?? 0,
                'losses': allStats['lose'] ?? 0,
                'goalsFor': goals['for'] ?? 0,
                'goalsAgainst': goals['against'] ?? 0,
                'goalDifference': teamData['goalsDiff'] ?? 0,
                'form': teamData['form'] ?? '',
              };
            }).toList();

            print(
              '[SUCCESS] EnhancedPremierLeagueService: Fetched league table from API-Football',
            );
            return leagueTable;
          } catch (e) {
            print('[ERROR] Parsing raw standings: $e');
            // Check if it's already flat but we didn't catch it
            return responseList
                .map((team) => Map<String, dynamic>.from(team as Map))
                .toList();
          }
        } else {
          throw Exception('No league table data in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch league table from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockLeagueTable();
        return [];
      }
    } else {
      return await _getMockLeagueTable();
    }
  }

  /// Get mock league table (fallback)
  Future<List<Map<String, dynamic>>> _getMockLeagueTable() async {
    try {
      return await _apiService.getMockStandings();
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock league table: $e',
      );
      throw Exception(
        'Failed to fetch league table from both API-Football and mock data: $e',
      );
    }
  }

  /// Get fixtures
  Future<List<Map<String, dynamic>>> getFixtures() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print(
          '[REFRESHING] EnhancedPremierLeagueService: Fetching fixtures from backend...',
        );
        final data = await _makeBackendRequest(
          '/fixtures',
          queryParams: {'leagueId': '39', 'season': '2024'},
        );

        if (data['response'] != null) {
          final fixturesData = data['response'] as List;

          // OPTION 1: Check if response is already processed fixtures
          if (fixturesData.isNotEmpty &&
              fixturesData.first is Map &&
              (fixturesData.first['homeTeamName'] != null ||
                  fixturesData.first['awayTeamName'] != null)) {
            return fixturesData
                .map((fixture) => Map<String, dynamic>.from(fixture as Map))
                .toList();
          }

          // OPTION 2: Handle nested API structure (raw API response)
          final fixtures = fixturesData.map((fixture) {
            final fInfo = fixture['fixture'] ?? {};
            final teams = fixture['teams'] ?? {};
            final homeTeam = teams['home'] ?? {};
            final awayTeam = teams['away'] ?? {};
            final goals = fixture['goals'] ?? {};

            return {
              'id': fInfo['id'],
              'homeTeamId': homeTeam['id']?.toString() ?? '0',
              'awayTeamId': awayTeam['id']?.toString() ?? '0',
              'homeTeamName': homeTeam['name'] ?? '',
              'awayTeamName': awayTeam['name'] ?? '',
              'homeTeamLogo': homeTeam['logo'] ?? '',
              'awayTeamLogo': awayTeam['logo'] ?? '',
              'homeTeamScore': goals['home'],
              'awayTeamScore': goals['away'],
              'date': fInfo['date'],
              'status': fInfo['status']?['short'] ?? 'NS',
              'venue': fInfo['venue']?['name'] ?? '',
              'referee': fInfo['referee'] ?? '',
            };
          }).toList();

          print(
            '[SUCCESS] EnhancedPremierLeagueService: Fetched ${fixtures.length} fixtures from API-Football',
          );
          return fixtures;
        } else {
          throw Exception('No fixtures data in API response');
        }
      } catch (e) {
        print(
          '[ERROR] EnhancedPremierLeagueService: Failed to fetch fixtures from API-Football: $e',
        );
        // print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        // return await _getMockFixtures();
        return [];
      }
    } else {
      return await _getMockFixtures();
    }
  }

  /// Get mock fixtures (fallback)
  Future<List<Map<String, dynamic>>> _getMockFixtures() async {
    try {
      return await _apiService.getMockFixtures();
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch mock fixtures: $e',
      );
      throw Exception(
        'Failed to fetch fixtures from both API-Football and mock data: $e',
      );
    }
  }

  // Helper methods for data transformation

  /// Map API position to our position format
  String _mapPosition(String? apiPosition) {
    if (apiPosition == null) return 'MID';

    const positionMap = {
      'Goalkeeper': 'GK',
      'Defender': 'DEF',
      'Midfielder': 'MID',
      'Attacker': 'FWD',
      'Forward': 'FWD',
    };
    return positionMap[apiPosition] ?? 'MID';
  }

  /// Calculate overall rating based on statistics
  int _calculateOverallRating(Map<String, dynamic>? stats) {
    if (stats == null) return 70;

    int rating = 70; // Base rating

    // Add points based on performance
    final goals =
        (_getNestedValue(stats, 'goals', ['goals', 'total']) ?? 0) as int;
    final assists =
        (_getNestedValue(stats, 'assists', ['goals', 'assists']) ?? 0) as int;
    final appearances =
        (_getNestedValue(stats, 'appearances', ['games', 'appearences']) ?? 0)
            as int;

    if (goals > 0) rating += (goals * 2).clamp(0, 10);
    if (assists > 0) rating += (assists * 1.5).round().clamp(0, 8);
    if (appearances > 10) rating += 5;

    return rating.clamp(50, 99);
  }

  /// Safe helper to get value from either flat or nested structure
  dynamic _getNestedValue(
    Map<String, dynamic>? data,
    String key,
    List<String> apiPath,
  ) {
    if (data == null) return null;

    // 1. Try flat structure (from our backend/Firestore)
    if (data.containsKey(key)) {
      return data[key];
    }

    // 2. Try nested structure (from raw API-Football)
    dynamic current = data;
    for (final segment in apiPath) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else {
        return null; // Return null if path not found or current is not a Map
      }
    }
    return current;
  }

  /// Estimate market value based on performance
  int _estimateMarketValue(Map<String, dynamic>? stats) {
    if (stats == null) return 1000000;

    int value = 1000000; // Base value

    final goals =
        (_getNestedValue(stats, 'goals', ['goals', 'total']) ?? 0) as int;
    final assists =
        (_getNestedValue(stats, 'assists', ['goals', 'assists']) ?? 0) as int;
    final appearances =
        (_getNestedValue(stats, 'appearances', ['games', 'appearences']) ?? 0)
            as int;

    // Add value based on performance
    if (goals > 0) value += goals * 5001000;
    if (assists > 0) value += assists * 3000000;
    if (appearances > 10) value += 2000000;

    return value.clamp(1000000, 200000000); // Cap at 200M
  }

  /// Extract player statistics
  Map<String, dynamic> _extractPlayerStats(Map<String, dynamic>? stats) {
    if (stats == null) {
      return {
        'goals': 0,
        'assists': 0,
        'minutesPlayed': 0,
        'shotsOnTarget': 0,
        'keyPasses': 0,
        'cleanSheets': 0,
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

    return {
      'goals': _getNestedValue(stats, 'goals', ['goals', 'total']) ?? 0,
      'assists': _getNestedValue(stats, 'assists', ['goals', 'assists']) ?? 0,
      'minutesPlayed':
          _getNestedValue(stats, 'minutesPlayed', ['games', 'minutes']) ?? 0,
      'appearances':
          _getNestedValue(stats, 'appearances', ['games', 'appearences']) ?? 0,
      'shotsOnTarget':
          _getNestedValue(stats, 'shotsOnTarget', ['shots', 'on']) ?? 0,
      'keyPasses': _getNestedValue(stats, 'keyPasses', ['passes', 'key']) ?? 0,
      'cleanSheets':
          _getNestedValue(stats, 'cleanSheets', ['goals', 'conceded']) == 0
          ? 1
          : 0,
      'tackles': _getNestedValue(stats, 'tackles', ['tackles', 'total']) ?? 0,
      'blocks': _getNestedValue(stats, 'blocks', ['tackles', 'blocks']) ?? 0,
      'interceptions':
          _getNestedValue(stats, 'interceptions', [
            'tackles',
            'interceptions',
          ]) ??
          0,
      'clearances':
          _getNestedValue(stats, 'clearances', ['tackles', 'clearances']) ?? 0,
      'saves': _getNestedValue(stats, 'saves', ['goals', 'saves']) ?? 0,
      'penaltySaves':
          _getNestedValue(stats, 'penaltySaves', ['penalty', 'saved']) ?? 0,
      'goalsAgainst':
          _getNestedValue(stats, 'goalsAgainst', ['goals', 'conceded']) ?? 0,
      'yellowCards':
          _getNestedValue(stats, 'yellowCards', ['cards', 'yellow']) ?? 0,
      'redCards': _getNestedValue(stats, 'redCards', ['cards', 'red']) ?? 0,
      'overallRating': _calculateOverallRating(stats),
    };
  }

  // Mock data methods (unchanged from original service)

  /// Get formations (always from mock data)
  Future<List<Formation>> getFormations() async {
    try {
      final data = await _apiService.getMockFormations();
      return data.map((formation) => Formation.fromJson(formation)).toList();
    } catch (e) {
      print(
        '[ERROR] EnhancedPremierLeagueService: Failed to fetch formations: $e',
      );
      throw Exception('Failed to fetch formations: $e');
    }
  }

  /// Get completed matches (always from mock data)
  Future<List<Map<String, dynamic>>> getCompletedMatches() async {
    return await _apiService.getMockCompletedMatches();
  }

  /// Get upcoming matches (always from mock data)
  Future<List<Map<String, dynamic>>> getUpcomingMatches() async {
    return await _apiService.getMockUpcomingMatches();
  }

  /// Get standings (always from mock data)
  Future<List<Map<String, dynamic>>> getStandings() async {
    return await _apiService.getMockStandings();
  }

  /// Get points (always from mock data)
  Future<Map<String, dynamic>> getPoints({String? playerId}) async {
    return await _apiService.getMockPoints(playerId: playerId);
  }

  /// Update points (always to mock data)
  Future<Map<String, dynamic>> updatePoints(
    Map<String, dynamic> pointsData,
  ) async {
    return await _apiService.updateMockPoints(pointsData);
  }

  /// Get leaderboard (always from mock data)
  Future<List<Map<String, dynamic>>> getLeaderboard() async {
    return await _apiService.getMockLeaderboard();
  }

  /// Get notifications (always from mock data)
  Future<List<Map<String, dynamic>>> getNotifications() async {
    return await _apiService.getMockNotifications();
  }

  /// Get how to play (always from mock data)
  Future<Map<String, dynamic>> getHowToPlay() async {
    return await _apiService.getMockHowToPlay();
  }

  /// Get historical stats (always from mock data)
  Future<Map<String, dynamic>> getHistoricalStats() async {
    return await _apiService.getMockHistoricalStats();
  }

  /// Get transfers (always from mock data)
  Future<List<Map<String, dynamic>>> getTransfers() async {
    return await _apiService.getMockTransfers();
  }

  /// Create transfer (always to mock data)
  Future<Map<String, dynamic>> createTransfer(
    Map<String, dynamic> transferData,
  ) async {
    return await _apiService.createMockTransfer(transferData);
  }

  /// Get trades (always from mock data)
  Future<List<Map<String, dynamic>>> getTrades() async {
    return await _apiService.getMockTrades();
  }

  /// Create trade (always to mock data)
  Future<Map<String, dynamic>> createTrade(
    Map<String, dynamic> tradeData,
  ) async {
    return await _apiService.createMockTrade(tradeData);
  }

  /// Create user (always to mock data)
  Future<Map<String, dynamic>> createUser(Map<String, dynamic> userData) async {
    return await _apiService.createMockUser(userData);
  }

  /// Mock login (always from mock data)
  Future<Map<String, dynamic>> mockLogin(Map<String, dynamic> loginData) async {
    return await _apiService.mockLogin(loginData);
  }

  /// Get user teams (always from mock data)
  Future<List<Map<String, dynamic>>> getUserTeams(String userId) async {
    return await _apiService.getMockUserTeams(userId);
  }

  /// Get cache status (always from mock data)
  Future<Map<String, dynamic>> getCacheStatus() async {
    return await _apiService.getMockCacheStatus();
  }

  /// Clear cache (always from mock data)
  Future<Map<String, dynamic>> clearCache() async {
    return await _apiService.clearMockCache();
  }

  /// Clear all premier league service data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print(
        '[INFO] EnhancedPremierLeagueService: Clearing all premier league service data...',
      );
      // EnhancedPremierLeagueService doesn't store local state, so just log
      print(
        '[SUCCESS] EnhancedPremierLeagueService: All premier league service data cleared',
      );
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Error clearing data: $e');
    }
  }
}
