import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/premier_league_team_model.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../utils/network_config.dart';

class PremierLeagueService {
  static const String _baseUrl = '/api/mock';
  
  // Get all Premier League teams
  Future<List<PremierLeagueTeam>> getAllTeams() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}/api/premier-league/teams'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          final teams = (data['data'] as List)
              .map((team) => PremierLeagueTeam.fromJson(team))
              .toList();
          return teams;
        }
        throw Exception('Invalid response format');
      }
      
      throw Exception('Failed to fetch teams');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockTeams();
      throw Exception('Failed to fetch teams from backend: $e');
    }
  }

  // Get team by ID
  Future<PremierLeagueTeam> getTeamById(String teamId) async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}/api/premier-league/teams/$teamId'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return PremierLeagueTeam.fromJson(data['data']);
        }
        throw Exception('Invalid response format');
      }
      
      throw Exception('Team not found');
    } catch (e) {
      // Return mock data as fallback
      // final teams = _getMockTeams();
      // final team = teams.firstWhere(
      //   (t) => t.id == teamId,
      //   orElse: () => throw Exception('Team not found'),
      // );
      // return team;
      throw Exception('Failed to fetch team from backend: $e');
    }
  }

  // Get team players
  Future<List<PremierLeaguePlayer>> getTeamPlayers(String teamId) async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players?teamId=$teamId'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return (data as List)
            .map((player) => PremierLeaguePlayer.fromJson(player))
            .toList();
      }
      
      throw Exception('Failed to fetch team players');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockTeamPlayers(teamId);
      throw Exception('Failed to fetch team players from backend: $e');
    }
  }

  // Get ALL players from ALL teams (for team builder)
  Future<List<PremierLeaguePlayer>> getAllPlayers() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/players'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return (data as List)
            .map((player) => PremierLeaguePlayer.fromJson(player))
            .toList();
      }
      
      throw Exception('Failed to fetch all players');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockAllPlayers();
      throw Exception('Failed to fetch all players from backend: $e');
    }
  }

  // Get team statistics
  Future<Map<String, dynamic>> getTeamStats(String teamId) async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}/api/premier-league/teams/$teamId/stats'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return Map<String, dynamic>.from(data['data']);
        }
        throw Exception('Invalid response format');
      }
      
      throw Exception('Failed to fetch team stats');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockTeamStats(teamId);
      throw Exception('Failed to fetch team stats from backend: $e');
    }
  }

  // Get player details with statistics
  Future<PremierLeaguePlayer> getPlayerDetails(String playerId) async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}/api/premier-league/players/$playerId'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          return PremierLeaguePlayer.fromJson(data['data']);
        }
        throw Exception('Invalid response format');
      }
      throw Exception('Player not found');
    } catch (e) {
      throw Exception('Failed to fetch player details from backend: $e');
    }
  }

  // Get league table
  Future<List<Map<String, dynamic>>> getLeagueTable() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/standings'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data);
      }
      
      throw Exception('Failed to fetch league table');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockLeagueTable();
      throw Exception('Failed to fetch league table from backend: $e');
    }
  }

  // Get formations
  Future<List<Formation>> getFormations() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/formations'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Handle both direct array response and success/data format
        List<dynamic> formationsList;
        if (data is List) {
          formationsList = data;
        } else if (data['success'] == true && data['data'] != null) {
          formationsList = data['data'] as List;
        } else {
          throw Exception('Invalid response format');
        }
        
        return formationsList
            .map((formation) => Formation.fromJson(formation))
            .toList();
      }
      
      throw Exception('Failed to fetch formations');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockFormations();
      throw Exception('Failed to fetch formations from backend: $e');
    }
  }

  // Get coaches
  Future<List<Coach>> getCoaches() async {
    try {
      final response = await http.get(
        Uri.parse('${NetworkConfig.backendUrl}$_baseUrl/coaches'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Handle both direct array response and success/data format
        List<dynamic> coachesList;
        if (data is List) {
          coachesList = data;
        } else if (data['success'] == true && data['data'] != null) {
          coachesList = data['data'] as List;
        } else {
          throw Exception('Invalid response format');
        }
        
        return coachesList
            .map((coach) => Coach.fromJson(coach))
            .toList();
      }
      
      throw Exception('Failed to fetch coaches');
    } catch (e) {
      // Return mock data as fallback
      // return _getMockCoaches();
      throw Exception('Failed to fetch coaches from backend: $e');
    }
  }

  // Mock data methods - COMMENTED OUT TO USE BACKEND MOCK DATA
  /*
  List<PremierLeagueTeam> _getMockTeams() {
    return [
      PremierLeagueTeam(
        id: 'arsenal',
        name: 'Arsenal',
        shortName: 'ARS',
        fullName: 'Arsenal Football Club',
        city: 'London',
        stadium: 'Emirates Stadium',
        founded: '1886',
        manager: 'Mikel Arteta',
        website: 'https://www.arsenal.com',
        primaryColor: '#EF0107',
        secondaryColor: '#063672',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/5/53/Arsenal_FC.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/5/53/Arsenal_FC.svg',
        leaguePosition: 1,
        points: 88,
        gamesPlayed: 38,
        wins: 28,
        draws: 5,
        losses: 5,
        goalsFor: 91,
        goalsAgainst: 29,
        goalDifference: 62,
      ),
      PremierLeagueTeam(
        id: 'manchester-city',
        name: 'Manchester City',
        shortName: 'MCI',
        fullName: 'Manchester City Football Club',
        city: 'Manchester',
        stadium: 'Etihad Stadium',
        founded: '1880',
        manager: 'Pep Guardiola',
        website: 'https://www.mancity.com',
        primaryColor: '#6CABDD',
        secondaryColor: '#1C2C5B',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/e/eb/Manchester_City_FC_badge.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/e/eb/Manchester_City_FC_badge.svg',
        leaguePosition: 2,
        points: 85,
        gamesPlayed: 38,
        wins: 26,
        draws: 7,
        losses: 5,
        goalsFor: 96,
        goalsAgainst: 34,
        goalDifference: 62,
      ),
      PremierLeagueTeam(
        id: 'manchester-united',
        name: 'Manchester United',
        shortName: 'MUN',
        fullName: 'Manchester United Football Club',
        city: 'Manchester',
        stadium: 'Old Trafford',
        founded: '1878',
        manager: 'Erik ten Hag',
        website: 'https://www.manutd.com',
        primaryColor: '#DA291C',
        secondaryColor: '#000000',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/7/7a/Manchester_United_FC_crest.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/7/7a/Manchester_United_FC_crest.svg',
        leaguePosition: 3,
        points: 75,
        gamesPlayed: 38,
        wins: 23,
        draws: 6,
        losses: 9,
        goalsFor: 58,
        goalsAgainst: 43,
        goalDifference: 15,
      ),
      PremierLeagueTeam(
        id: 'newcastle-united',
        name: 'Newcastle United',
        shortName: 'NEW',
        fullName: 'Newcastle United Football Club',
        city: 'Newcastle',
        stadium: 'St James\' Park',
        founded: '1892',
        manager: 'Eddie Howe',
        website: 'https://www.nufc.co.uk',
        primaryColor: '#000000',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/5/56/Newcastle_United_Logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/5/56/Newcastle_United_Logo.svg',
        leaguePosition: 4,
        points: 71,
        gamesPlayed: 38,
        wins: 19,
        draws: 14,
        losses: 5,
        goalsFor: 68,
        goalsAgainst: 33,
        goalDifference: 35,
      ),
      PremierLeagueTeam(
        id: 'liverpool',
        name: 'Liverpool',
        shortName: 'LIV',
        fullName: 'Liverpool Football Club',
        city: 'Liverpool',
        stadium: 'Anfield',
        founded: '1892',
        manager: 'Jürgen Klopp',
        website: 'https://www.liverpoolfc.com',
        primaryColor: '#C8102E',
        secondaryColor: '#00A398',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/0/0c/Liverpool_FC.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/0/0c/Liverpool_FC.svg',
        leaguePosition: 5,
        points: 67,
        gamesPlayed: 38,
        wins: 19,
        draws: 10,
        losses: 9,
        goalsFor: 75,
        goalsAgainst: 47,
        goalDifference: 28,
      ),
      PremierLeagueTeam(
        id: 'brighton-hove-albion',
        name: 'Brighton & Hove Albion',
        shortName: 'BHA',
        fullName: 'Brighton & Hove Albion Football Club',
        city: 'Brighton',
        stadium: 'Amex Stadium',
        founded: '1901',
        manager: 'Roberto De Zerbi',
        website: 'https://www.brightonandhovealbion.com',
        primaryColor: '#0057B8',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/f/fd/Brighton_%26_Hove_Albion_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/f/fd/Brighton_%26_Hove_Albion_logo.svg',
        leaguePosition: 6,
        points: 62,
        gamesPlayed: 38,
        wins: 18,
        draws: 8,
        losses: 12,
        goalsFor: 72,
        goalsAgainst: 53,
        goalDifference: 19,
      ),
      PremierLeagueTeam(
        id: 'aston-villa',
        name: 'Aston Villa',
        shortName: 'AVL',
        fullName: 'Aston Villa Football Club',
        city: 'Birmingham',
        stadium: 'Villa Park',
        founded: '1874',
        manager: 'Unai Emery',
        website: 'https://www.avfc.co.uk',
        primaryColor: '#95BFE5',
        secondaryColor: '#7B003C',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Aston_Villa_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Aston_Villa_logo.svg',
        leaguePosition: 7,
        points: 61,
        gamesPlayed: 38,
        wins: 18,
        draws: 7,
        losses: 13,
        goalsFor: 51,
        goalsAgainst: 46,
        goalDifference: 5,
      ),
      PremierLeagueTeam(
        id: 'tottenham-hotspur',
        name: 'Tottenham Hotspur',
        shortName: 'TOT',
        fullName: 'Tottenham Hotspur Football Club',
        city: 'London',
        stadium: 'Tottenham Hotspur Stadium',
        founded: '1882',
        manager: 'Ange Postecoglou',
        website: 'https://www.tottenhamhotspur.com',
        primaryColor: '#FFFFFF',
        secondaryColor: '#132257',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/b/b4/Tottenham_Hotspur.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/b/b4/Tottenham_Hotspur.svg',
        leaguePosition: 8,
        points: 60,
        gamesPlayed: 38,
        wins: 18,
        draws: 6,
        losses: 14,
        goalsFor: 70,
        goalsAgainst: 63,
        goalDifference: 7,
      ),
      PremierLeagueTeam(
        id: 'brentford',
        name: 'Brentford',
        shortName: 'BRE',
        fullName: 'Brentford Football Club',
        city: 'London',
        stadium: 'Gtech Community Stadium',
        founded: '1889',
        manager: 'Thomas Frank',
        website: 'https://www.brentfordfc.com',
        primaryColor: '#E30613',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/2/2a/Brentford_FC_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/2/2a/Brentford_FC_logo.svg',
        leaguePosition: 9,
        points: 59,
        gamesPlayed: 38,
        wins: 15,
        draws: 14,
        losses: 9,
        goalsFor: 58,
        goalsAgainst: 46,
        goalDifference: 12,
      ),
      PremierLeagueTeam(
        id: 'fulham',
        name: 'Fulham',
        shortName: 'FUL',
        fullName: 'Fulham Football Club',
        city: 'London',
        stadium: 'Craven Cottage',
        founded: '1879',
        manager: 'Marco Silva',
        website: 'https://www.fulhamfc.com',
        primaryColor: '#FFFFFF',
        secondaryColor: '#000000',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/e/eb/Fulham_FC_%28shield%29.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/e/eb/Fulham_FC_%28shield%29.svg',
        leaguePosition: 10,
        points: 52,
        gamesPlayed: 38,
        wins: 15,
        draws: 7,
        losses: 16,
        goalsFor: 55,
        goalsAgainst: 53,
        goalDifference: 2,
      ),
      PremierLeagueTeam(
        id: 'crystal-palace',
        name: 'Crystal Palace',
        shortName: 'CRY',
        fullName: 'Crystal Palace Football Club',
        city: 'London',
        stadium: 'Selhurst Park',
        founded: '1905',
        manager: 'Roy Hodgson',
        website: 'https://www.cpfc.co.uk',
        primaryColor: '#1B458F',
        secondaryColor: '#C4122E',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/a/a2/Crystal_Palace_FC_logo_%282022%29.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/a/a2/Crystal_Palace_FC_logo_%282022%29.svg',
        leaguePosition: 11,
        points: 45,
        gamesPlayed: 38,
        wins: 11,
        draws: 12,
        losses: 15,
        goalsFor: 40,
        goalsAgainst: 49,
        goalDifference: -9,
      ),
      PremierLeagueTeam(
        id: 'chelsea',
        name: 'Chelsea',
        shortName: 'CHE',
        fullName: 'Chelsea Football Club',
        city: 'London',
        stadium: 'Stamford Bridge',
        founded: '1905',
        manager: 'Mauricio Pochettino',
        website: 'https://www.chelseafc.com',
        primaryColor: '#034694',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/c/cc/Chelsea_FC.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/c/cc/Chelsea_FC.svg',
        leaguePosition: 12,
        points: 44,
        gamesPlayed: 38,
        wins: 11,
        draws: 11,
        losses: 16,
        goalsFor: 38,
        goalsAgainst: 47,
        goalDifference: -9,
      ),
      PremierLeagueTeam(
        id: 'wolves',
        name: 'Wolves',
        shortName: 'WOL',
        fullName: 'Wolverhampton Wanderers Football Club',
        city: 'Wolverhampton',
        stadium: 'Molineux Stadium',
        founded: '1877',
        manager: 'Gary O\'Neil',
        website: 'https://www.wolves.co.uk',
        primaryColor: '#FDB913',
        secondaryColor: '#000000',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/f/fc/Wolverhampton_Wanderers.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/f/fc/Wolverhampton_Wanderers.svg',
        leaguePosition: 13,
        points: 41,
        gamesPlayed: 38,
        wins: 11,
        draws: 8,
        losses: 19,
        goalsFor: 31,
        goalsAgainst: 58,
        goalDifference: -27,
      ),
      PremierLeagueTeam(
        id: 'west-ham-united',
        name: 'West Ham United',
        shortName: 'WHU',
        fullName: 'West Ham United Football Club',
        city: 'London',
        stadium: 'London Stadium',
        founded: '1895',
        manager: 'David Moyes',
        website: 'https://www.whufc.com',
        primaryColor: '#7A263A',
        secondaryColor: '#1BB1E7',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/c/c2/West_Ham_United_FC_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/c/c2/West_Ham_United_FC_logo.svg',
        leaguePosition: 14,
        points: 40,
        gamesPlayed: 38,
        wins: 11,
        draws: 7,
        losses: 20,
        goalsFor: 42,
        goalsAgainst: 55,
        goalDifference: -13,
      ),
      PremierLeagueTeam(
        id: 'bournemouth',
        name: 'Bournemouth',
        shortName: 'BOU',
        fullName: 'AFC Bournemouth',
        city: 'Bournemouth',
        stadium: 'Vitality Stadium',
        founded: '1899',
        manager: 'Andoni Iraola',
        website: 'https://www.afcb.co.uk',
        primaryColor: '#DA291C',
        secondaryColor: '#000000',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/e/e5/AFC_Bournemouth_%282013%29.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/e/e5/AFC_Bournemouth_%282013%29.svg',
        leaguePosition: 15,
        points: 39,
        gamesPlayed: 38,
        wins: 11,
        draws: 6,
        losses: 21,
        goalsFor: 37,
        goalsAgainst: 71,
        goalDifference: -34,
      ),
      PremierLeagueTeam(
        id: 'nottingham-forest',
        name: 'Nottingham Forest',
        shortName: 'NFO',
        fullName: 'Nottingham Forest Football Club',
        city: 'Nottingham',
        stadium: 'City Ground',
        founded: '1865',
        manager: 'Nuno Espírito Santo',
        website: 'https://www.nottinghamforest.co.uk',
        primaryColor: '#DD0000',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/e/e5/Nottingham_Forest_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/e/e5/Nottingham_Forest_logo.svg',
        leaguePosition: 16,
        points: 32,
        gamesPlayed: 38,
        wins: 9,
        draws: 5,
        losses: 24,
        goalsFor: 34,
        goalsAgainst: 69,
        goalDifference: -35,
      ),
      PremierLeagueTeam(
        id: 'everton',
        name: 'Everton',
        shortName: 'EVE',
        fullName: 'Everton Football Club',
        city: 'Liverpool',
        stadium: 'Goodison Park',
        founded: '1878',
        manager: 'Sean Dyche',
        website: 'https://www.evertonfc.com',
        primaryColor: '#003399',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/7/7c/Everton_FC_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/7/7c/Everton_FC_logo.svg',
        leaguePosition: 17,
        points: 36,
        gamesPlayed: 38,
        wins: 8,
        draws: 12,
        losses: 18,
        goalsFor: 34,
        goalsAgainst: 57,
        goalDifference: -23,
      ),
      PremierLeagueTeam(
        id: 'luton-town',
        name: 'Luton Town',
        shortName: 'LUT',
        fullName: 'Luton Town Football Club',
        city: 'Luton',
        stadium: 'Kenilworth Road',
        founded: '1885',
        manager: 'Rob Edwards',
        website: 'https://www.lutontown.co.uk',
        primaryColor: '#FF6B35',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Luton_Town_FC_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Luton_Town_FC_logo.svg',
        leaguePosition: 18,
        points: 26,
        gamesPlayed: 38,
        wins: 6,
        draws: 8,
        losses: 24,
        goalsFor: 39,
        goalsAgainst: 65,
        goalDifference: -26,
      ),
      PremierLeagueTeam(
        id: 'burnley',
        name: 'Burnley',
        shortName: 'BUR',
        fullName: 'Burnley Football Club',
        city: 'Burnley',
        stadium: 'Turf Moor',
        founded: '1882',
        manager: 'Vincent Kompany',
        website: 'https://www.burnleyfootballclub.com',
        primaryColor: '#6C1D45',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/6/62/Burnley_FC_Logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/6/62/Burnley_FC_Logo.svg',
        leaguePosition: 19,
        points: 24,
        gamesPlayed: 38,
        wins: 5,
        draws: 9,
        losses: 24,
        goalsFor: 41,
        goalsAgainst: 78,
        goalDifference: -37,
      ),
      PremierLeagueTeam(
        id: 'sheffield-united',
        name: 'Sheffield United',
        shortName: 'SHU',
        fullName: 'Sheffield United Football Club',
        city: 'Sheffield',
        stadium: 'Bramall Lane',
        founded: '1889',
        manager: 'Chris Wilder',
        website: 'https://www.sufc.co.uk',
        primaryColor: '#EE2737',
        secondaryColor: '#FFFFFF',
        logoUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Sheffield_United_FC_logo.svg',
        crestUrl: 'https://upload.wikimedia.org/wikipedia/en/9/9f/Sheffield_United_FC_logo.svg',
        leaguePosition: 20,
        points: 16,
        gamesPlayed: 38,
        wins: 3,
        draws: 7,
        losses: 28,
        goalsFor: 35,
        goalsAgainst: 104,
        goalDifference: -69,
      ),
    ];
  }

  List<PremierLeaguePlayer> _getMockTeamPlayers(String teamId) {
    // Return mock players for a specific team
    final team = _getMockTeams().firstWhere((t) => t.id == teamId);
    return _generateMockPlayersForTeam(team);
  }

  List<PremierLeaguePlayer> _getMockAllPlayers() {
    // Return all players from all teams
    final teams = _getMockTeams();
    final allPlayers = <PremierLeaguePlayer>[];
    
    for (final team in teams) {
      allPlayers.addAll(_generateMockPlayersForTeam(team));
    }
    
    return allPlayers;
  }

  List<PremierLeaguePlayer> _generateMockPlayersForTeam(PremierLeagueTeam team) {
    final players = <PremierLeaguePlayer>[];
    
    // Generate 25 players per team (typical Premier League squad size)
    for (int i = 1; i <= 25; i++) {
      final position = _getRandomPosition();
      final price = _getRandomPrice(position);
      final points = _getRandomPoints(position);
      final form = _getRandomForm();
      final totalPoints = _getRandomTotalPoints();
      
      players.add(PremierLeaguePlayer(
        id: '${team.id}_player_$i',
        name: _getRandomPlayerName(team.name, i),
        position: position,
        teamId: team.id,
        teamName: team.name,
        teamShortName: team.shortName,
        nationality: _getRandomNationality(),
        age: 18 + (i % 20), // Ages 18-37
        price: price,
        points: points,
        photoUrl: _getRandomPlayerPhoto(),
        stats: _getRandomStats(position),
        isInjured: i % 20 == 0, // 5% chance of injury
        form: form,
        totalPoints: totalPoints,
      ));
    }
    
    return players;
  }

  String _getRandomPosition() {
    final positions = ['GK', 'DEF', 'MID', 'FWD'];
    return positions[DateTime.now().millisecondsSinceEpoch % positions.length];
  }

  double _getRandomPrice(String position) {
    switch (position) {
      case 'GK':
        return 400 + (DateTime.now().millisecondsSinceEpoch % 600); // $400-$1000
      case 'DEF':
        return 300 + (DateTime.now().millisecondsSinceEpoch % 700); // $300-$1000
      case 'MID':
        return 400 + (DateTime.now().millisecondsSinceEpoch % 800); // $400-$1200
      case 'FWD':
        return 500 + (DateTime.now().millisecondsSinceEpoch % 1000); // $500-$1500
      default:
        return 400 + (DateTime.now().millisecondsSinceEpoch % 600);
    }
  }

  int _getRandomPoints(String position) {
    // Generate realistic points based on position and performance
    final random = DateTime.now().millisecondsSinceEpoch;
    
    switch (position) {
      case 'GK':
        // Goalkeepers: 25-75 points (clean sheets, saves, assists)
        return 25 + (random % 50);
      case 'DEF':
        // Defenders: 30-80 points (clean sheets, goals, assists)
        return 30 + (random % 50);
      case 'MID':
        // Midfielders: 35-85 points (goals, assists, clean sheets)
        return 35 + (random % 50);
      case 'FWD':
        // Forwards: 40-90 points (goals, assists)
        return 40 + (random % 50);
      default:
        return 30 + (random % 40);
    }
  }

  int _getRandomForm() {
    // Generate form rating 1-10 with weighted distribution
    final random = DateTime.now().millisecondsSinceEpoch;
    final rand = random % 100;
    
    if (rand < 10) return 1 + (random % 3);      // 10% chance for 1-3 (poor form)
    if (rand < 30) return 4 + (random % 3);      // 20% chance for 4-6 (average form)
    if (rand < 70) return 7 + (random % 2);      // 40% chance for 7-8 (good form)
    if (rand < 90) return 9;                     // 20% chance for 9 (very good form)
    return 10;                                    // 10% chance for 10 (excellent form)
  }

  int _getRandomTotalPoints() {
    // Generate realistic fantasy points based on performance
    final random = DateTime.now().millisecondsSinceEpoch;
    return 50 + (random % 200); // 50-249 points
  }

  String _getRandomPlayerName(String teamName, int index) {
    final surnames = ['Smith', 'Johnson', 'Williams', 'Brown', 'Jones', 'Garcia', 'Miller', 'Davis', 'Rodriguez', 'Martinez'];
    final firstNames = ['James', 'John', 'Robert', 'Michael', 'William', 'David', 'Richard', 'Joseph', 'Thomas', 'Christopher'];
    
    final firstName = firstNames[index % firstNames.length];
    final surname = surnames[index % surnames.length];
    
    return '$firstName $surname';
  }

  String _getRandomNationality() {
    final nationalities = ['England', 'Spain', 'France', 'Germany', 'Brazil', 'Argentina', 'Portugal', 'Netherlands', 'Belgium', 'Italy'];
    return nationalities[DateTime.now().millisecondsSinceEpoch % nationalities.length];
  }

  String? _getRandomPlayerPhoto() {
    // Return a placeholder photo URL
    return 'https://via.placeholder.com/150x150/cccccc/666666?text=Player';
  }

  Map<String, dynamic> _getRandomStats(String position) {
    final random = DateTime.now().millisecondsSinceEpoch;
    
    switch (position) {
      case 'GK':
        return {
          'goals': 0,
          'assists': random % 3, // 0-2 assists
          'cleanSheets': random % 8, // 0-7 clean sheets
          'saves': 50 + (random % 100), // 50-149 saves
          'penaltySaves': random % 3, // 0-2 penalty saves
        };
      case 'DEF':
        return {
          'goals': random % 6, // 0-5 goals
          'assists': random % 8, // 0-7 assists
          'cleanSheets': random % 12, // 0-11 clean sheets
          'tackles': 20 + (random % 80), // 20-99 tackles
          'interceptions': 15 + (random % 60), // 15-74 interceptions
        };
      case 'MID':
        return {
          'goals': random % 10, // 0-9 goals
          'assists': random % 12, // 0-11 assists
          'cleanSheets': random % 8, // 0-7 clean sheets
          'passes': 200 + (random % 800), // 200-999 passes
          'keyPasses': 10 + (random % 40), // 10-49 key passes
        };
      case 'FWD':
        return {
          'goals': 5 + (random % 20), // 5-24 goals
          'assists': random % 15, // 0-14 assists
          'shots': 20 + (random % 60), // 20-79 shots
          'shotsOnTarget': 10 + (random % 30), // 10-39 shots on target
          'dribbles': 15 + (random % 50), // 15-64 dribbles
        };
      default:
        return {
          'goals': random % 5,
          'assists': random % 5,
        };
    }
  }

  Map<String, dynamic> _getMockTeamStats(String teamId) {
    return {
      'goalsScored': 50 + (DateTime.now().millisecondsSinceEpoch % 50),
      'goalsConceded': 30 + (DateTime.now().millisecondsSinceEpoch % 40),
      'cleanSheets': 10 + (DateTime.now().millisecondsSinceEpoch % 15),
      'possession': 45 + (DateTime.now().millisecondsSinceEpoch % 30),
      'passAccuracy': 75 + (DateTime.now().millisecondsSinceEpoch % 20),
    };
  }

  List<Map<String, dynamic>> _getMockLeagueTable() {
    final teams = _getMockTeams();
    return teams.map((team) => {
      'position': team.leaguePosition,
      'team': team.name,
      'played': team.gamesPlayed,
      'won': team.wins,
      'drawn': team.draws,
      'lost': team.losses,
      'for': team.goalsFor,
      'against': team.goalsAgainst,
      'gd': team.goalDifference,
      'points': team.points,
    }).toList();
  }

  List<Formation> _getMockFormations() {
    return [
      Formation(
        id: '4-4-2', 
        name: '4-4-2', 
        positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
        description: 'Classic balanced formation with solid defense and midfield',
      ),
      Formation(
        id: '4-3-3', 
        name: '4-3-3', 
        positions: {'GK': 1, 'DEF': 4, 'MID': 3, 'FWD': 3},
        description: 'Attacking formation with three forwards',
      ),
      Formation(
        id: '3-5-2', 
        name: '3-5-2', 
        positions: {'GK': 1, 'DEF': 3, 'MID': 5, 'FWD': 2},
        description: 'Midfield-heavy formation with wing-backs',
      ),
      Formation(
        id: '4-2-3-1', 
        name: '4-2-3-1', 
        positions: {'GK': 1, 'DEF': 4, 'MID': 5, 'FWD': 1},
        description: 'Modern formation with attacking midfielders',
      ),
      Formation(
        id: '3-4-3', 
        name: '3-4-3', 
        positions: {'GK': 1, 'DEF': 3, 'MID': 4, 'FWD': 3},
        description: 'Attacking formation with three forwards and wing-backs',
      ),
      Formation(
        id: '5-3-2', 
        name: '5-3-2', 
        positions: {'GK': 1, 'DEF': 5, 'MID': 3, 'FWD': 2},
        description: 'Defensive formation with five defenders',
      ),
    ];
  }

  List<Coach> _getMockCoaches() {
    return [
      Coach(
        id: 'pep-guardiola',
        name: 'Pep Guardiola',
        teamId: 'manchester-city',
        teamName: 'Manchester City',
        teamShortName: 'MCI',
        nationality: 'Spanish',
        age: 52,
        photoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cb/Pep_Guardiola_2017.jpg/800px-Pep_Guardiola_2017.jpg',
        experienceYears: 15,
        rating: 4.8,
        formation: '4-3-3',
        style: 'Attacking',
        points: 85,
      ),
      Coach(
        id: 'mikel-arteta',
        name: 'Mikel Arteta',
        teamId: 'arsenal',
        teamName: 'Arsenal',
        teamShortName: 'ARS',
        nationality: 'Spanish',
        age: 41,
        photoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/Mikel_Arteta_2017.jpg/800px-Mikel_Arteta_2017.jpg',
        experienceYears: 4,
        rating: 4.2,
        formation: '4-3-3',
        style: 'Attacking',
        points: 75,
      ),
      Coach(
        id: 'jurgen-klopp',
        name: 'Jürgen Klopp',
        teamId: 'liverpool',
        teamName: 'Liverpool',
        teamShortName: 'LIV',
        nationality: 'German',
        age: 56,
        photoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/67/J%C3%BCrgen_Klopp_2016.jpg/800px-J%C3%BCrgen_Klopp_2016.jpg',
        experienceYears: 20,
        rating: 4.6,
        formation: '4-3-3',
        style: 'High Pressing',
        points: 80,
      ),
      Coach(
        id: 'erik-ten-hag',
        name: 'Erik ten Hag',
        teamId: 'manchester-united',
        teamName: 'Manchester United',
        teamShortName: 'MUN',
        nationality: 'Dutch',
        age: 53,
        photoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/Erik_ten_Hag_2019.jpg/800px-Erik_ten_Hag_2019.jpg',
        experienceYears: 8,
        rating: 3.8,
        formation: '4-2-3-1',
        style: 'Possession',
        points: 65,
      ),
      Coach(
        id: 'eddie-howe',
        name: 'Eddie Howe',
        teamId: 'newcastle-united',
        teamName: 'Newcastle United',
        teamShortName: 'NEW',
        nationality: 'English',
        age: 45,
        photoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/Eddie_Howe_2017.jpg/800px-Eddie_Howe_2017.jpg',
        experienceYears: 12,
        rating: 3.9,
        formation: '4-3-3',
        style: 'Attacking',
        points: 68,
      ),
    ];
  }
  */
}
