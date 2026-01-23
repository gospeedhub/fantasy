import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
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
      print('[REFRESHING] EnhancedPremierLeagueService: Initialized with API-Football configuration');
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to toggle data source: $e');
    }
  }
  
  /// Get current data source status
  static Map<String, dynamic> getDataSourceInfo() {
    return ApiFootballConfigService.getConfigInfo();
  }
  
  /// Make backend API request for API-Football data
  Future<Map<String, dynamic>> _makeBackendRequest(String endpoint, {Map<String, String>? queryParams}) async {
    try {
      final baseUrl = NetworkConfig.backendUrl; // Use NetworkConfig for production URL
      final uri = Uri.parse('$baseUrl/api/api-football$endpoint');
      final uriWithParams = queryParams != null 
          ? uri.replace(queryParameters: queryParams)
          : uri;
      
      print('[REFRESHING] EnhancedPremierLeagueService: Making backend request to $endpoint');
      
      final response = await http.get(
        uriWithParams,
        headers: {
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('[SUCCESS] EnhancedPremierLeagueService: Backend request successful');
        
        // Update last sync time
        await ApiFootballConfigService.updateLastSync();
        
        return data;
      } else {
        throw Exception('Backend request failed with status ${response.statusCode}');
      }
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Backend request failed: $e');
      throw Exception('Failed to fetch data from backend: $e');
    }
  }
  
  /// Get all Premier League teams
  Future<List<PremierLeagueTeam>> getAllTeams() async {
    print('[DEBUG] EnhancedPremierLeagueService: getAllTeams() called');
    print('[DEBUG] EnhancedPremierLeagueService: useRealData = ${ApiFootballConfigService.useRealData}');
    
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching teams from backend...');
        final data = await _makeBackendRequest('/teams', queryParams: {
          'leagueId': '39', // Premier League ID
          'season': '2023'
        });
        
        print('[DEBUG] EnhancedPremierLeagueService: Backend response received: ${data.toString().substring(0, 200)}...');
        
        if (data['response'] != null) {
          final teams = (data['response'] as List).map((teamData) {
            final team = teamData['team'];
            final venue = teamData['venue'];
            
            return PremierLeagueTeam(
              id: team['id'].toString(),
              name: team['name'] ?? '',
              shortName: team['code'] ?? team['name']?.substring(0, 3).toUpperCase() ?? '',
              fullName: team['name'] ?? '',
              city: venue['city'] ?? '',
              stadium: venue['name'] ?? '',
              founded: team['founded']?.toString() ?? '0',
              logoUrl: team['logo'] ?? '',
              crestUrl: team['logo'] ?? '', // Use logo as crest
              primaryColor: '#1e40af', // Default blue
              secondaryColor: '#ffffff', // Default white
              leaguePosition: 0, // Will be updated from standings
              points: 0,
              gamesPlayed: 0,
              wins: 0,
              draws: 0,
              losses: 0,
              goalsFor: 0,
              goalsAgainst: 0,
              goalDifference: 0,
              manager: 'Unknown', // Not available in teams endpoint
              website: team['website'] ?? '',
            );
          }).toList();
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched ${teams.length} teams from API-Football');
          return teams;
        } else {
          print('[ERROR] EnhancedPremierLeagueService: No teams data in API response');
          throw Exception('No teams data in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch teams from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockTeams();
      }
    } else {
      print('[REFRESHING] EnhancedPremierLeagueService: useRealData is false, using mock data');
      return await _getMockTeams();
    }
  }
  
  /// Get mock teams (fallback)
  Future<List<PremierLeagueTeam>> _getMockTeams() async {
    try {
      final response = await _apiService.getMockTeams();
      return response.map((team) => PremierLeagueTeam.fromJson(team)).toList();
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock teams: $e');
      throw Exception('Failed to fetch teams from both API-Football and mock data: $e');
    }
  }
  
  /// Get team by ID
  Future<PremierLeagueTeam> getTeamById(String teamId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching team $teamId from backend...');
        final data = await _makeBackendRequest('/teams', queryParams: {
          'teamId': teamId
        });
        
        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final teamData = (data['response'] as List).first;
          final team = teamData['team'];
          final venue = teamData['venue'];
          
          final teamModel = PremierLeagueTeam(
            id: team['id'].toString(),
            name: team['name'] ?? '',
            shortName: team['code'] ?? team['name']?.substring(0, 3).toUpperCase() ?? '',
            fullName: team['name'] ?? '',
            city: venue['city'] ?? '',
            stadium: venue['name'] ?? '',
            founded: team['founded']?.toString() ?? '0',
            logoUrl: team['logo'] ?? '',
            crestUrl: team['logo'] ?? '', // Use logo as crest
            primaryColor: '#1e40af',
            secondaryColor: '#ffffff',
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
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched team ${teamModel.name} from API-Football');
          return teamModel;
        } else {
          throw Exception('Team not found in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch team from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockTeamById(teamId);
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team: $e');
      throw Exception('Failed to fetch team from both API-Football and mock data: $e');
    }
  }
  
  /// Get team players
  Future<List<PremierLeaguePlayer>> getTeamPlayers(String teamId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching players for team $teamId from backend...');
        final data = await _makeBackendRequest('/players', queryParams: {
          'teamId': teamId,
          'season': '2023'
        });
        
        if (data['response'] != null) {
          final players = (data['response'] as List).map((playerData) {
            final player = playerData['player'];
            final statistics = playerData['statistics']?.isNotEmpty == true 
                ? playerData['statistics'][0] 
                : null;
            
            return PremierLeaguePlayer(
              id: player['id'].toString(),
              name: player['name'] ?? '',
              teamId: teamId,
              teamShortName: 'TBD', // Will be updated from team data
              position: _mapPosition(statistics?['games']?['position']),
              age: player['age'] ?? 0,
              nationality: player['nationality'] ?? '',
              price: _estimateMarketValue(statistics).toDouble(),
              photoUrl: player['photo'] ?? '',
              teamName: 'TBD', // Will be updated from team data
              imageUrl: player['photo'] ?? '',
              points: 0,
              stats: _extractPlayerStats(statistics),
            );
          }).toList();
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched ${players.length} players from API-Football');
          return players;
        } else {
          throw Exception('No players data in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch players from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockTeamPlayers(teamId);
      }
    } else {
      return await _getMockTeamPlayers(teamId);
    }
  }
  
  /// Get mock team players (fallback)
  Future<List<PremierLeaguePlayer>> _getMockTeamPlayers(String teamId) async {
    try {
      print('[REFRESHING] EnhancedPremierLeagueService: Fetching mock players for team $teamId...');
      
      // First, get all players since there's a team ID mismatch between teams.json and players.json
      final response = await _apiService.getMockPlayers();
      final allPlayers = response.map((player) => PremierLeaguePlayer.fromJson(player)).toList();
      
      // Get team data to find the correct team name
      final teamsResponse = await _apiService.getMockTeams();
      final teams = teamsResponse.map((team) => PremierLeagueTeam.fromJson(team)).toList();
      
      // Find the team by ID
      final selectedTeam = teams.firstWhere(
        (team) => team.id == teamId,
        orElse: () => throw Exception('Team with ID $teamId not found'),
      );
      
      print('[INFO] EnhancedPremierLeagueService: Found team ${selectedTeam.name} (ID: $teamId)');
      
      // Filter players by team name since team IDs don't match between teams.json and players.json
      final filteredPlayers = allPlayers.where((player) => 
        player.teamName.toLowerCase() == selectedTeam.name.toLowerCase()
      ).toList();
      
      print('[SUCCESS] EnhancedPremierLeagueService: Fetched ${filteredPlayers.length} mock players for team ${selectedTeam.name} (ID: $teamId)');
      return filteredPlayers;
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team players for team $teamId: $e');
      // Final fallback - return empty list if everything fails
      print('[WARNING] EnhancedPremierLeagueService: Returning empty player list for team $teamId');
      return [];
    }
  }
  
  /// Get ALL players from ALL teams (for team builder)
  Future<List<PremierLeaguePlayer>> getAllPlayers() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching all players from API-Football...');
        // Get all teams first
        final teams = await getAllTeams();
        List<PremierLeaguePlayer> allPlayers = [];
        
        // Fetch players from each team (this will use many API calls)
        for (final team in teams) {
          try {
            final teamPlayers = await getTeamPlayers(team.id);
            // Update team information in player data
            final updatedPlayers = teamPlayers.map((player) {
              return PremierLeaguePlayer(
                id: player.id,
                name: player.name,
                teamId: team.id,
                teamShortName: team.shortName,
                position: player.position,
                age: player.age,
                nationality: player.nationality,
                price: player.price,
                photoUrl: player.photoUrl,
                teamName: team.name,
                imageUrl: player.imageUrl,
                points: player.points,
                stats: player.stats,
              );
            }).toList();
            
            allPlayers.addAll(updatedPlayers);
          } catch (e) {
            print('[ERROR] EnhancedPremierLeagueService: Failed to fetch players for team ${team.name}: $e');
            // Continue with other teams
          }
        }
        
        print('[SUCCESS] EnhancedPremierLeagueService: Fetched ${allPlayers.length} total players from API-Football');
        return allPlayers;
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch all players from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockAllPlayers();
      }
    } else {
      return await _getMockAllPlayers();
    }
  }
  
  /// Get mock all players (fallback)
  Future<List<PremierLeaguePlayer>> _getMockAllPlayers() async {
    try {
      final response = await _apiService.getMockPlayers();
      return response.map((player) => PremierLeaguePlayer.fromJson(player)).toList();
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock all players: $e');
      throw Exception('Failed to fetch all players from both API-Football and mock data: $e');
    }
  }
  
  /// Get player details with statistics
  Future<PremierLeaguePlayer> getPlayerDetails(String playerId) async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching player details for $playerId from backend...');
        final data = await _makeBackendRequest('/players/$playerId/statistics', queryParams: {
          'season': '2023'
        });
        
        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final playerData = (data['response'] as List).first;
          final player = playerData['player'];
          final statistics = playerData['statistics']?.isNotEmpty == true 
              ? playerData['statistics'][0] 
              : null;
          
          final playerModel = PremierLeaguePlayer(
            id: player['id'].toString(),
            name: player['name'] ?? '',
            teamId: statistics?['team']?['id']?.toString() ?? '0',
            teamShortName: statistics?['team']?['name']?.substring(0, 3).toUpperCase() ?? 'TBD',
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
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched player details for ${playerModel.name} from API-Football');
          return playerModel;
        } else {
          print('[WARNING] EnhancedPremierLeagueService: Player $playerId not found in API-Football data');
          return await _getMockPlayerDetails(playerId);
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch player details from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockPlayerDetails(playerId);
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock player details for $playerId: $e');
      // Return a default player if not found in mock data
      return PremierLeaguePlayer(
        id: playerId,
        name: 'Unknown Player',
        teamId: '0',
        teamShortName: 'TBD',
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
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching team stats for $teamId from backend...');
        final data = await _makeBackendRequest('/standings', queryParams: {
          'leagueId': '39',
          'season': '2023'
        });
        
        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          // Find the team in standings
          final standings = data['response'] as List;
          final teamStanding = standings.firstWhere(
            (standing) => standing['team']['id'].toString() == teamId,
            orElse: () => standings.first, // Fallback to first team if not found
          );
          
          final leagueData = teamStanding['league'];
          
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
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched team stats from API-Football');
          return teamStats;
        } else {
          throw Exception('No team stats data in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch team stats from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockTeamStats(teamId);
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock team stats: $e');
      throw Exception('Failed to fetch team stats from both API-Football and mock data: $e');
    }
  }
  
  /// Get league table
  Future<List<Map<String, dynamic>>> getLeagueTable() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching league table from backend...');
        final data = await _makeBackendRequest('/standings', queryParams: {
          'leagueId': '39',
          'season': '2023'
        });
        
        if (data['response'] != null && (data['response'] as List).isNotEmpty) {
          final standings = (data['response'] as List).first['league']['standings'][0];
          
          final leagueTable = (standings as List).map((team) {
            return {
              'position': team['rank'],
              'teamId': team['team']['id'].toString(),
              'teamName': team['team']['name'],
              'points': team['points'],
              'gamesPlayed': team['all']['played'],
              'wins': team['all']['win'],
              'draws': team['all']['draw'],
              'losses': team['all']['lose'],
              'goalsFor': team['all']['goals']['for'],
              'goalsAgainst': team['all']['goals']['against'],
              'goalDifference': team['goalsDiff'],
              'form': team['form'],
            };
          }).toList();
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched league table from API-Football');
          return leagueTable;
        } else {
          throw Exception('No league table data in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch league table from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockLeagueTable();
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock league table: $e');
      throw Exception('Failed to fetch league table from both API-Football and mock data: $e');
    }
  }
  
  /// Get fixtures
  Future<List<Map<String, dynamic>>> getFixtures() async {
    if (ApiFootballConfigService.useRealData) {
      try {
        print('[REFRESHING] EnhancedPremierLeagueService: Fetching fixtures from backend...');
        final data = await _makeBackendRequest('/fixtures', queryParams: {
          'leagueId': '39',
          'season': '2023'
        });
        
        if (data['response'] != null) {
          final fixtures = (data['response'] as List).map((fixture) {
            return {
              'id': fixture['fixture']['id'],
              'homeTeamId': fixture['teams']['home']['id'].toString(),
              'awayTeamId': fixture['teams']['away']['id'].toString(),
              'homeTeamName': fixture['teams']['home']['name'],
              'awayTeamName': fixture['teams']['away']['name'],
              'homeTeamScore': fixture['goals']['home'],
              'awayTeamScore': fixture['goals']['away'],
              'date': fixture['fixture']['date'],
              'status': fixture['fixture']['status']['short'],
              'venue': fixture['fixture']['venue']['name'],
              'referee': fixture['fixture']['referee'],
            };
          }).toList();
          
          print('[SUCCESS] EnhancedPremierLeagueService: Fetched ${fixtures.length} fixtures from API-Football');
          return fixtures;
        } else {
          throw Exception('No fixtures data in API response');
        }
      } catch (e) {
        print('[ERROR] EnhancedPremierLeagueService: Failed to fetch fixtures from API-Football: $e');
        print('[REFRESHING] EnhancedPremierLeagueService: Falling back to mock data...');
        return await _getMockFixtures();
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
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch mock fixtures: $e');
      throw Exception('Failed to fetch fixtures from both API-Football and mock data: $e');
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
      'Forward': 'FWD'
    };
    return positionMap[apiPosition] ?? 'MID';
  }
  
  /// Calculate overall rating based on statistics
  int _calculateOverallRating(Map<String, dynamic>? stats) {
    if (stats == null) return 70;
    
    int rating = 70; // Base rating
    
    // Add points based on performance
    final goals = (stats['goals']?['total'] ?? 0) as int;
    final assists = (stats['goals']?['assists'] ?? 0) as int;
    final appearances = (stats['games']?['appearences'] ?? 0) as int;
    
    if (goals > 0) rating += (goals * 2).clamp(0, 10);
    if (assists > 0) rating += (assists * 1.5).round().clamp(0, 8);
    if (appearances > 10) rating += 5;
    
    return rating.clamp(50, 99);
  }
  
  /// Estimate market value based on performance
  int _estimateMarketValue(Map<String, dynamic>? stats) {
    if (stats == null) return 1000000;
    
    int value = 1000000; // Base value
    
    final goals = (stats['goals']?['total'] ?? 0) as int;
    final assists = (stats['goals']?['assists'] ?? 0) as int;
    final appearances = (stats['games']?['appearences'] ?? 0) as int;
    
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
      'goals': stats['goals']?['total'] ?? 0,
      'assists': stats['goals']?['assists'] ?? 0,
      'minutesPlayed': stats['games']?['minutes'] ?? 0,
      'shotsOnTarget': stats['shots']?['on'] ?? 0,
      'keyPasses': stats['passes']?['key'] ?? 0,
      'cleanSheets': stats['goals']?['conceded'] == 0 ? 1 : 0,
      'tackles': stats['tackles']?['total'] ?? 0,
      'blocks': stats['tackles']?['blocks'] ?? 0,
      'interceptions': stats['tackles']?['interceptions'] ?? 0,
      'clearances': stats['tackles']?['clearances'] ?? 0,
      'saves': stats['goals']?['saves'] ?? 0,
      'penaltySaves': stats['penalty']?['saved'] ?? 0,
      'goalsAgainst': stats['goals']?['conceded'] ?? 0,
      'yellowCards': stats['cards']?['yellow'] ?? 0,
      'redCards': stats['cards']?['red'] ?? 0,
    };
  }
  
  // Mock data methods (unchanged from original service)
  
  /// Get formations (always from mock data)
  Future<List<Formation>> getFormations() async {
    try {
      final data = await _apiService.getMockFormations();
      return data.map((formation) => Formation.fromJson(formation)).toList();
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch formations: $e');
      throw Exception('Failed to fetch formations: $e');
    }
  }
  
  /// Get coaches (always from mock data)
  Future<List<Coach>> getCoaches() async {
    try {
      final data = await _apiService.getMockCoaches();
      return data.map((coach) => Coach.fromJson(coach)).toList();
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Failed to fetch coaches: $e');
      throw Exception('Failed to fetch coaches: $e');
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
  Future<Map<String, dynamic>> updatePoints(Map<String, dynamic> pointsData) async {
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
  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> transferData) async {
    return await _apiService.createMockTransfer(transferData);
  }
  
  /// Get trades (always from mock data)
  Future<List<Map<String, dynamic>>> getTrades() async {
    return await _apiService.getMockTrades();
  }
  
  /// Create trade (always to mock data)
  Future<Map<String, dynamic>> createTrade(Map<String, dynamic> tradeData) async {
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
      print('[INFO] EnhancedPremierLeagueService: Clearing all premier league service data...');
      // EnhancedPremierLeagueService doesn't store local state, so just log
      print('[SUCCESS] EnhancedPremierLeagueService: All premier league service data cleared');
    } catch (e) {
      print('[ERROR] EnhancedPremierLeagueService: Error clearing data: $e');
    }
  }
}
