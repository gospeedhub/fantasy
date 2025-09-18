import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../models/premier_league_player_model.dart';
import '../models/premier_league_team_model.dart';
import '../models/user_team_model.dart';

/// Direct Firestore Service for fetching data without backend processing
/// This service provides direct access to Firestore collections for improved performance
class DirectFirestoreService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Getter for testing purposes
  FirebaseFirestore get firestore => _firestore;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Cache for frequently accessed data
  final Map<String, Map<String, dynamic>> _playerCache = {};
  final Map<String, Map<String, dynamic>> _teamCache = {};
  final Map<String, Map<String, dynamic>> _userTeamCache = {};
  final Map<String, List<Map<String, dynamic>>> _playerStatsCache = {};

  // Cache expiration (5 minutes)
  static const Duration _cacheExpiration = Duration(minutes: 5);
  final Map<String, DateTime> _cacheTimestamps = {};

  @override
  void onInit() {
    super.onInit();
    print('[INFO] DirectFirestoreService initialized');
  }

  // ============================================================================
  // USER TEAM MANAGEMENT METHODS
  // ============================================================================

  /// Get user's fantasy team data directly from Firestore
  Future<Map<String, dynamic>?> getUserTeam(String userId) async {
    try {
      // Check cache first
      if (_isCacheValid('userTeam_$userId')) {
        return _userTeamCache['userTeam_$userId'];
      }

      print('[STATUS] DirectFirestoreService: Fetching user team for $userId');
      
      final doc = await _firestore
          .collection('userTeams')
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (doc.docs.isEmpty) {
        print('[WARNING] No team found for user $userId');
        return null;
      }

      final teamData = doc.docs.first.data();
      teamData['id'] = doc.docs.first.id;

      // Cache the result
      _userTeamCache['userTeam_$userId'] = teamData;
      _cacheTimestamps['userTeam_$userId'] = DateTime.now();

      print('[SUCCESS] User team loaded: ${teamData['teamName']}');
      return teamData;
    } catch (e) {
      print('[ERROR] Error fetching user team: $e');
      return null;
    }
  }

  /// Watch user team changes in real-time
  Stream<Map<String, dynamic>?> watchUserTeam(String userId) {
    return _firestore
        .collection('userTeams')
        .where('userId', isEqualTo: userId)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      
      final teamData = snapshot.docs.first.data();
      teamData['id'] = snapshot.docs.first.id;
      
      // Update cache
      _userTeamCache['userTeam_$userId'] = teamData;
      _cacheTimestamps['userTeam_$userId'] = DateTime.now();
      
      return teamData;
    });
  }

  /// Get user profile data
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      print('👤 DirectFirestoreService: Fetching user profile for $userId');
      
      final doc = await _firestore.collection('users').doc(userId).get();
      
      if (!doc.exists) {
        print('[WARNING] No user profile found for $userId');
        return null;
      }

      final userData = doc.data()!;
      userData['id'] = doc.id;

      print('[SUCCESS] User profile loaded: ${userData['displayName']}');
      return userData;
    } catch (e) {
      print('[ERROR] Error fetching user profile: $e');
      return null;
    }
  }

  // ============================================================================
  // PLAYER DATA METHODS
  // ============================================================================

  /// Get player details by ID
  Future<Map<String, dynamic>?> getPlayer(String playerId) async {
    try {
      // Check cache first
      if (_isCacheValid('player_$playerId')) {
        return _playerCache['player_$playerId'];
      }

      print('[INFO] DirectFirestoreService: Fetching player $playerId');
      
      final doc = await _firestore.collection('players').doc(playerId).get();
      
      if (!doc.exists) {
        print('[WARNING] Player $playerId not found');
        return null;
      }

      final playerData = doc.data()!;
      playerData['id'] = doc.id;

      // Cache the result
      _playerCache['player_$playerId'] = playerData;
      _cacheTimestamps['player_$playerId'] = DateTime.now();

      print('[SUCCESS] Player loaded: ${playerData['name']}');
      return playerData;
    } catch (e) {
      print('[ERROR] Error fetching player: $e');
      return null;
    }
  }

  /// Get multiple players by IDs (batch operation)
  Future<List<Map<String, dynamic>>> getPlayers(List<String> playerIds) async {
    try {
      print('[INFO] DirectFirestoreService: Fetching ${playerIds.length} players');
      
      // Check cache for all players
      final cachedPlayers = <Map<String, dynamic>>[];
      final uncachedIds = <String>[];
      
      for (final id in playerIds) {
        if (_isCacheValid('player_$id')) {
          cachedPlayers.add(_playerCache['player_$id']!);
        } else {
          uncachedIds.add(id);
        }
      }

      if (uncachedIds.isEmpty) {
        print('[SUCCESS] All players loaded from cache');
        return cachedPlayers;
      }

      // Fetch uncached players in batches
      final fetchedPlayers = <Map<String, dynamic>>[];
      const batchSize = 10; // Firestore 'in' query limit
      
      for (int i = 0; i < uncachedIds.length; i += batchSize) {
        final batch = uncachedIds.skip(i).take(batchSize).toList();
        
        final snapshot = await _firestore
            .collection('players')
            .where(FieldPath.documentId, whereIn: batch)
            .get();

        for (final doc in snapshot.docs) {
          final playerData = doc.data();
          playerData['id'] = doc.id;
          
          fetchedPlayers.add(playerData);
          
          // Cache the result
          _playerCache['player_${doc.id}'] = playerData;
          _cacheTimestamps['player_${doc.id}'] = DateTime.now();
        }
      }

      // Combine cached and fetched players
      final allPlayers = [...cachedPlayers, ...fetchedPlayers];
      
      print('[SUCCESS] Loaded ${allPlayers.length} players (${cachedPlayers.length} cached, ${fetchedPlayers.length} fetched)');
      return allPlayers;
    } catch (e) {
      print('[ERROR] Error fetching players: $e');
      return [];
    }
  }

  /// Get players with their statistics
  Future<List<Map<String, dynamic>>> getPlayersWithStats(List<String> playerIds) async {
    try {
      print('[STATUS] DirectFirestoreService: Fetching players with stats for ${playerIds.length} players');
      
      final players = await getPlayers(playerIds);
      final playersWithStats = <Map<String, dynamic>>[];
      
      for (final player in players) {
        final playerId = player['id'] as String;
        final stats = await getPlayerStatistics(playerId);
        
        playersWithStats.add({
          ...player,
          'statistics': stats,
          'totalPoints': stats?['fantasy']?['pointsTotal'] ?? 0,
        });
      }
      
      print('[SUCCESS] Loaded ${playersWithStats.length} players with statistics');
      return playersWithStats;
    } catch (e) {
      print('[ERROR] Error fetching players with stats: $e');
      return [];
    }
  }

  // ============================================================================
  // PLAYER STATISTICS METHODS
  // ============================================================================

  /// Get player statistics
  Future<Map<String, dynamic>?> getPlayerStatistics(String playerId) async {
    try {
      // Check cache first
      if (_isCacheValid('playerStats_$playerId')) {
        return _playerStatsCache['playerStats_$playerId']?.first;
      }

      print('📈 DirectFirestoreService: Fetching statistics for player $playerId');
      
      // Try to get aggregated stats first
      final aggregatedDoc = await _firestore
          .collection('player_stats')
          .doc(playerId)
          .get();

      if (aggregatedDoc.exists) {
        final statsData = aggregatedDoc.data()!;
        
        // Cache the result
        _playerStatsCache['playerStats_$playerId'] = [statsData];
        _cacheTimestamps['playerStats_$playerId'] = DateTime.now();
        
        print('[SUCCESS] Player statistics loaded from aggregated data');
        return statsData;
      }

      // Fallback: Calculate from match stats
      print('[WARNING] No aggregated stats found, calculating from match data...');
      return await _calculatePlayerStatsFromMatches(playerId);
    } catch (e) {
      print('[ERROR] Error fetching player statistics: $e');
      return null;
    }
  }

  /// Calculate player stats from individual match data
  Future<Map<String, dynamic>?> _calculatePlayerStatsFromMatches(String playerId) async {
    try {
      final matchStatsSnapshot = await _firestore
          .collection('player_match_stats')
          .where('playerId', isEqualTo: playerId)
          .get();

      if (matchStatsSnapshot.docs.isEmpty) {
        print('[WARNING] No match stats found for player $playerId');
        return null;
      }

      // Aggregate the match statistics
      int totalGoals = 0;
      int totalAssists = 0;
      int totalCleanSheets = 0;
      int totalAppearances = 0;
      double totalPoints = 0;

      for (final doc in matchStatsSnapshot.docs) {
        final matchData = doc.data();
        totalGoals += (matchData['goals'] ?? 0) as int;
        totalAssists += (matchData['assists'] ?? 0) as int;
        totalCleanSheets += (matchData['cleanSheets'] ?? 0) as int;
        totalAppearances += 1;
        totalPoints += (matchData['points'] ?? 0).toDouble();
      }

      final aggregatedStats = {
        'playerId': playerId,
        'fantasy': {
          'pointsTotal': totalPoints.round(),
          'goals': totalGoals,
          'assists': totalAssists,
          'cleanSheets': totalCleanSheets,
          'appearances': totalAppearances,
        },
        'calculatedFromMatches': true,
        'lastUpdated': FieldValue.serverTimestamp(),
      };

      // Cache the calculated result
      _playerStatsCache['playerStats_$playerId'] = [aggregatedStats];
      _cacheTimestamps['playerStats_$playerId'] = DateTime.now();

      print('[SUCCESS] Player statistics calculated from ${matchStatsSnapshot.docs.length} matches');
      return aggregatedStats;
    } catch (e) {
      print('[ERROR] Error calculating player stats: $e');
      return null;
    }
  }

  // ============================================================================
  // TEAM DATA METHODS
  // ============================================================================

  /// Get Premier League team by ID
  Future<Map<String, dynamic>?> getTeam(String teamId) async {
    try {
      // Check cache first
      if (_isCacheValid('team_$teamId')) {
        return _teamCache['team_$teamId'];
      }

      print('[INFO] DirectFirestoreService: Fetching team $teamId');
      
      final doc = await _firestore.collection('teams').doc(teamId).get();
      
      if (!doc.exists) {
        print('[WARNING] Team $teamId not found');
        return null;
      }

      final teamData = doc.data()!;
      teamData['id'] = doc.id;

      // Cache the result
      _teamCache['team_$teamId'] = teamData;
      _cacheTimestamps['team_$teamId'] = DateTime.now();

      print('[SUCCESS] Team loaded: ${teamData['name']}');
      return teamData;
    } catch (e) {
      print('[ERROR] Error fetching team: $e');
      return null;
    }
  }

  /// Get all Premier League teams
  Future<List<Map<String, dynamic>>> getAllTeams() async {
    try {
      print('[INFO] DirectFirestoreService: Fetching all teams');
      
      final snapshot = await _firestore.collection('teams').get();
      
      final teams = snapshot.docs.map((doc) {
        final teamData = doc.data();
        teamData['id'] = doc.id;
        return teamData;
      }).toList();

      print('[SUCCESS] Loaded ${teams.length} teams');
      return teams;
    } catch (e) {
      print('[ERROR] Error fetching teams: $e');
      return [];
    }
  }

  /// Get team players
  Future<List<Map<String, dynamic>>> getTeamPlayers(String teamId) async {
    try {
      print('[INFO] DirectFirestoreService: Fetching players for team $teamId');
      
      final snapshot = await _firestore
          .collection('players')
          .where('teamId', isEqualTo: int.parse(teamId))
          .get();

      final players = snapshot.docs.map((doc) {
        final playerData = doc.data();
        playerData['id'] = doc.id;
        return playerData;
      }).toList();

      print('[SUCCESS] Loaded ${players.length} players for team $teamId');
      return players;
    } catch (e) {
      print('[ERROR] Error fetching team players: $e');
      return [];
    }
  }

  /// Get team statistics
  Future<Map<String, dynamic>?> getTeamStatistics(String teamId) async {
    try {
      print('[STATUS] DirectFirestoreService: Fetching team statistics for $teamId');
      
      // Try to get team stats from standings or dedicated collection
      final standingsSnapshot = await _firestore
          .collection('standings')
          .where('teamId', isEqualTo: teamId)
          .limit(1)
          .get();

      if (standingsSnapshot.docs.isNotEmpty) {
        final statsData = standingsSnapshot.docs.first.data();
        print('[SUCCESS] Team statistics loaded from standings');
        return statsData;
      }

      // Fallback: Calculate from team players' stats
      print('[WARNING] No team stats found, calculating from player data...');
      return await _calculateTeamStatsFromPlayers(teamId);
    } catch (e) {
      print('[ERROR] Error fetching team statistics: $e');
      return null;
    }
  }

  /// Calculate team stats from player data
  Future<Map<String, dynamic>?> _calculateTeamStatsFromPlayers(String teamId) async {
    try {
      final teamPlayers = await getTeamPlayers(teamId);
      
      if (teamPlayers.isEmpty) {
        print('[WARNING] No players found for team $teamId');
        return null;
      }

      int totalGoals = 0;
      int totalAssists = 0;
      int totalPoints = 0;
      int totalAppearances = 0;

      for (final player in teamPlayers) {
        final playerId = player['id'] as String;
        final playerStats = await getPlayerStatistics(playerId);
        
        if (playerStats != null) {
          final fantasy = playerStats['fantasy'] as Map<String, dynamic>?;
          totalGoals += (fantasy?['goals'] ?? 0) as int;
          totalAssists += (fantasy?['assists'] ?? 0) as int;
          totalPoints += (fantasy?['pointsTotal'] ?? 0) as int;
          totalAppearances += (fantasy?['appearances'] ?? 0) as int;
        }
      }

      final teamStats = {
        'teamId': teamId,
        'totalGoals': totalGoals,
        'totalAssists': totalAssists,
        'totalPoints': totalPoints,
        'totalAppearances': totalAppearances,
        'playerCount': teamPlayers.length,
        'calculatedFromPlayers': true,
        'lastUpdated': FieldValue.serverTimestamp(),
      };

      print('[SUCCESS] Team statistics calculated from ${teamPlayers.length} players');
      return teamStats;
    } catch (e) {
      print('[ERROR] Error calculating team stats: $e');
      return null;
    }
  }

  // ============================================================================
  // LEAGUE DATA METHODS
  // ============================================================================

  /// Get league standings
  Future<List<Map<String, dynamic>>> getLeagueStandings() async {
    try {
      print('[INFO] DirectFirestoreService: Fetching league standings');
      
      final snapshot = await _firestore
          .collection('standings')
          .orderBy('position')
          .get();

      final standings = snapshot.docs.map((doc) {
        final standingData = doc.data();
        standingData['id'] = doc.id;
        return standingData;
      }).toList();

      print('[SUCCESS] Loaded ${standings.length} team standings');
      return standings;
    } catch (e) {
      print('[ERROR] Error fetching league standings: $e');
      return [];
    }
  }

  /// Get fantasy league leaderboard
  Future<List<Map<String, dynamic>>> getFantasyLeaderboard() async {
    try {
      print('[INFO] DirectFirestoreService: Fetching fantasy leaderboard');
      
      final snapshot = await _firestore
          .collection('leaderboard')
          .orderBy('totalPoints', descending: true)
          .limit(100)
          .get();

      final leaderboard = snapshot.docs.map((doc) {
        final leaderData = doc.data();
        leaderData['id'] = doc.id;
        return leaderData;
      }).toList();

      print('[SUCCESS] Loaded ${leaderboard.length} leaderboard entries');
      return leaderboard;
    } catch (e) {
      print('[ERROR] Error fetching fantasy leaderboard: $e');
      return [];
    }
  }

  // ============================================================================
  // UTILITY METHODS
  // ============================================================================

  /// Check if cache is still valid
  bool _isCacheValid(String key) {
    final timestamp = _cacheTimestamps[key];
    if (timestamp == null) return false;
    
    return DateTime.now().difference(timestamp) < _cacheExpiration;
  }

  /// Clear all caches
  void clearCache() {
    _playerCache.clear();
    _teamCache.clear();
    _userTeamCache.clear();
    _playerStatsCache.clear();
    _cacheTimestamps.clear();
    print('[INFO] DirectFirestoreService: All caches cleared');
  }

  /// Clear specific cache
  void clearCacheForKey(String key) {
    _playerCache.remove(key);
    _teamCache.remove(key);
    _userTeamCache.remove(key);
    _playerStatsCache.remove(key);
    _cacheTimestamps.remove(key);
    print('[INFO] DirectFirestoreService: Cache cleared for $key');
  }

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  /// Check if user is authenticated
  bool get isAuthenticated => _auth.currentUser != null;

  // ============================================================================
  // CONVERSION METHODS (for compatibility with existing models)
  // ============================================================================

  /// Convert Firestore player data to PremierLeaguePlayer model
  PremierLeaguePlayer? convertToPlayerModel(Map<String, dynamic> playerData) {
    try {
      return PremierLeaguePlayer.fromJson(playerData);
    } catch (e) {
      print('[ERROR] Error converting player data to model: $e');
      return null;
    }
  }

  /// Convert Firestore team data to PremierLeagueTeam model
  PremierLeagueTeam? convertToTeamModel(Map<String, dynamic> teamData) {
    try {
      return PremierLeagueTeam.fromJson(teamData);
    } catch (e) {
      print('[ERROR] Error converting team data to model: $e');
      return null;
    }
  }

  /// Convert Firestore user team data to UserTeam model
  UserTeam? convertToUserTeamModel(Map<String, dynamic> teamData) {
    try {
      return UserTeam.fromJson(teamData);
    } catch (e) {
      print('[ERROR] Error converting user team data to model: $e');
      return null;
    }
  }
}
