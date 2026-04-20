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

  // Cache expiration (15 minutes) - OPTIMIZATION: Increased from 5 to 15 mins to reduce reads
  static const Duration _cacheExpiration = Duration(minutes: 15);
  final Map<String, DateTime> _cacheTimestamps = {};
  final RxString currentSeason = ''.obs; // Dynamic source of truth

  @override
  void onInit() {
    super.onInit();
    print('[INFO] DirectFirestoreService initialized');
    _initializeSeason();
  }

  /// Initialize the current season from Firestore config
  Future<void> _initializeSeason() async {
    try {
      final configDoc = await _firestore
          .collection('systemConfig')
          .doc('gameweekConfig')
          .get();

      if (configDoc.exists && configDoc.data() != null) {
        final data = configDoc.data()!;
        final newSeason = data['season'] as String?;
        if (newSeason != null && newSeason.isNotEmpty) {
          currentSeason.value = newSeason;
          print(
            '[INFO] DirectFirestoreService: Current season resolved: $newSeason',
          );
        }
      }
    } catch (e) {
      print('[ERROR] DirectFirestoreService: Failed to initialize season - $e');
    }
  }

  // ============================================================================
  // USER TEAM MANAGEMENT METHODS
  // ============================================================================

  /// Get user's fantasy team data directly from Firestore
  Future<Map<String, dynamic>?> getUserTeam(String userId) async {
    try {
      // Check cache first
      if (_isCacheValid('userTeam_$userId')) {
        print(
          '[CACHE] DirectFirestoreService: Using cached user team for $userId',
        );
        return _userTeamCache['userTeam_$userId'];
      }

      print('[STATUS] DirectFirestoreService: Fetching user team for $userId');

      // Try direct document access first (faster if userId is the doc ID)
      try {
        final doc = await _firestore.collection('userTeams').doc(userId).get();

        if (doc.exists) {
          final teamData = doc.data()!;
          teamData['id'] = doc.id;

          // Cache the result
          _userTeamCache['userTeam_$userId'] = teamData;
          _cacheTimestamps['userTeam_$userId'] = DateTime.now();

          print(
            '[SUCCESS] User team loaded via direct doc access: ${teamData['teamName']}',
          );
          return teamData;
        }
      } catch (directDocError) {
        print(
          '[DEBUG] DirectFirestoreService: Direct doc access failed, trying query: $directDocError',
        );
      }

      // Fallback to query method if direct doc access doesn't work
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

      print('[SUCCESS] User team loaded via query: ${teamData['teamName']}');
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

  /// Get ALL players from Firestore (for team builder)
  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    try {
      print(
        '[INFO] DirectFirestoreService: Fetching players BY TEAM (Batch Mode)',
      );

      // 1. Fetch All Teams First
      final teamsSnapshot = await _firestore.collection('teams').get();
      final teamsList = teamsSnapshot.docs.map((doc) => doc.data()).toList();

      if (teamsList.isEmpty) {
        print(
          '[WARNING] No teams found. Falling back to fetching all players.',
        );
        // Fallback to old method if no teams exist
        final snapshot = await _firestore.collection('players').get();
        return snapshot.docs
            .map((doc) => doc.data() as Map<String, dynamic>)
            .toList();
      }

      print(
        '[INFO] Found ${teamsList.length} teams. Starting parallel player fetches...',
      );

      // 2. Parallel Fetch: Query players for each team
      // This ensures that every player we get is DEFINITELY associated with that team
      List<Future<List<Map<String, dynamic>>>> futures = [];

      for (final teamData in teamsList) {
        final teamId =
            teamData['id']?.toString() ?? teamData['team_id']?.toString();
        if (teamId == null) continue;

        // Extract Authoritative Team Details
        final authTeamName =
            teamData['name'] ??
            teamData['teamName'] ??
            teamData['team_name'] ??
            'Unknown Team';
        final authTeamShortName =
            teamData['shortName'] ??
            teamData['short_name'] ??
            teamData['code'] ??
            teamData['abbreviation'] ??
            _deriveShortName(
              authTeamName,
            ); // Fallback to derivation if missing in Team Doc

        // Create Future for this team's players
        futures.add(() async {
          try {
            // Query using string ID to match backend
            // Note: We use execute the query for both string and potentially int if needed,
            // but backend says it uses string.
            final qSnapshot = await _firestore
                .collection('players')
                .where('teamId', isEqualTo: teamId)
                .get();

            return qSnapshot.docs.map((doc) {
              final data = doc.data();
              final normalizedData = Map<String, dynamic>.from(data);

              // ---------------------------------------------------------
              //  OVERWRITE WITH AUTHORITATIVE TEAM DATA
              // ---------------------------------------------------------
              normalizedData['teamName'] = authTeamName;
              normalizedData['teamShortName'] = authTeamShortName;
              normalizedData['teamId'] = teamId;

              // Normalize other fields
              normalizedData['position'] =
                  data['position'] ?? data['element_type'];
              normalizedData['photoUrl'] =
                  data['photoUrl'] ??
                  data['photo_url'] ??
                  data['image_url'] ??
                  data['imageUrl'];
              normalizedData['points'] = data['points'] ?? data['total_points'];
              normalizedData['id'] = doc.id;

              return normalizedData;
            }).toList();
          } catch (e) {
            print(
              '[ERROR] Failed to fetch players for team $authTeamName ($teamId): $e',
            );
            return <Map<String, dynamic>>[];
          }
        }());
      }

      // 3. Wait for all queries to complete and flatten results
      final List<List<Map<String, dynamic>>> results = await Future.wait(
        futures,
      );
      final List<Map<String, dynamic>> allPlayers = results
          .expand((x) => x)
          .toList();

      print(
        '[SUCCESS] DirectFirestoreService: Fetched ${allPlayers.length} total players via Team Batching',
      );

      // 4. (Optional) Check for unassigned players?
      // The user requested "fetch by teams", so we implicitly filter out unassigned players.
      // This is GOOD behavior for the game.

      return allPlayers;
    } catch (e) {
      print('[ERROR] Error fetching all players: $e');
      return [];
    }
  }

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
      print(
        '[INFO] DirectFirestoreService: Fetching ${playerIds.length} players',
      );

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

      print(
        '[SUCCESS] Loaded ${allPlayers.length} players (${cachedPlayers.length} cached, ${fetchedPlayers.length} fetched)',
      );
      return allPlayers;
    } catch (e) {
      print('[ERROR] Error fetching players: $e');
      return [];
    }
  }

  /// Get players with their statistics
  Future<List<Map<String, dynamic>>> getPlayersWithStats(
    List<String> playerIds,
  ) async {
    try {
      print(
        '[STATUS] DirectFirestoreService: Fetching players with stats for ${playerIds.length} players',
      );

      // 1. Fetch all players in batch
      final players = await getPlayers(playerIds);

      // 2. Fetch all stats in parallel
      final statsResults = await getPlayersStatistics(
        playerIds,
        season: currentSeason.value,
      );

      // 3. Combine results
      final playersWithStats = <Map<String, dynamic>>[];
      for (final player in players) {
        final playerId = player['id'] as String;
        final stats = statsResults[playerId];

        playersWithStats.add({
          ...player,
          'statistics': stats,
          'totalPoints': stats?['fantasy']?['pointsTotal'] ?? 0,
        });
      }

      print(
        '[SUCCESS] Loaded ${playersWithStats.length} players with statistics',
      );
      return playersWithStats;
    } catch (e) {
      print('[ERROR] Error fetching players with stats: $e');
      return [];
    }
  }

  /// Get multiple players' statistics in parallel (Optimization)
  Future<Map<String, Map<String, dynamic>?>> getPlayersStatistics(
    List<String> playerIds, {
    String? season,
  }) async {
    try {
      final results = <String, Map<String, dynamic>?>{};
      final futures = <String, Future<Map<String, dynamic>?>>{};

      final targetSeason = season ?? currentSeason.value;
      if (targetSeason.isEmpty) {
        throw Exception(
          'Season not provided and currentSeason not yet initialized',
        );
      }

      for (final id in playerIds) {
        futures[id] = getPlayerStatistics(id, season: targetSeason);
      }

      final statsList = await Future.wait(futures.values);
      final keys = futures.keys.toList();

      for (int i = 0; i < keys.length; i++) {
        results[keys[i]] = statsList[i];
      }

      return results;
    } catch (e) {
      print('[ERROR] Error fetching multiple player statistics: $e');
      return {};
    }
  }

  // ============================================================================
  // PLAYER STATISTICS METHODS
  // ============================================================================

  /// Get player statistics
  /// Firestore path: players/{playerId}/statistics/{seasonId}
  Future<Map<String, dynamic>?> getPlayerStatistics(
    String playerId, {
    String? season,
  }) async {
    try {
      final targetSeason = season ?? currentSeason.value;
      if (targetSeason.isEmpty) {
        throw Exception(
          'Season not provided and currentSeason not yet initialized',
        );
      }

      final cacheKey = 'playerStats_${playerId}_$targetSeason';

      // Check cache first
      if (_isCacheValid(cacheKey)) {
        return _playerStatsCache[cacheKey]?.first;
      }

      print(
        '📈 DirectFirestoreService: Fetching statistics for player $playerId (season: $targetSeason)',
      );

      // Sanitize season ID for Firestore document ID (2024/25 -> 2024_25)
      final seasonId = targetSeason.replaceAll('/', '_');

      // Get player statistics from subcollection
      final statsDoc = await _firestore
          .collection('players')
          .doc(playerId)
          .collection('statistics')
          .doc(seasonId)
          .get();

      if (statsDoc.exists) {
        final statsData = statsDoc.data()!;

        // Cache the result
        _playerStatsCache[cacheKey] = [statsData];
        _cacheTimestamps[cacheKey] = DateTime.now();

        print('[SUCCESS] Player statistics loaded from Firestore');
        return statsData;
      }

      print(
        '[WARNING] No statistics found for player $playerId in season $season',
      );
      return null;
    } catch (e) {
      print('[ERROR] Error fetching player statistics: $e');
      return null;
    }
  }

  /// Calculate player stats from individual match data
  Future<Map<String, dynamic>?> _calculatePlayerStatsFromMatches(
    String playerId,
  ) async {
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

      print(
        '[SUCCESS] Player statistics calculated from ${matchStatsSnapshot.docs.length} matches',
      );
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

      // Handle teamId (should already be string)
      final teamIdValue = teamId.toString();

      final snapshot = await _firestore
          .collection('players')
          .where('teamId', isEqualTo: teamIdValue)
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

  /// Get team statistics from standings
  /// Firestore path: standings/{seasonId}/teams/{teamId}
  Future<Map<String, dynamic>?> getTeamStatistics(
    String teamId, {
    String season = '2024/25',
  }) async {
    try {
      print(
        '[STATUS] DirectFirestoreService: Fetching team statistics for $teamId (season: $season)',
      );

      // Sanitize season ID for Firestore document ID (2024/25 -> 2024_25)
      final seasonId = season.replaceAll('/', '_');

      // Get team stats from standings subcollection
      final standingDoc = await _firestore
          .collection('standings')
          .doc(seasonId)
          .collection('teams')
          .doc(teamId)
          .get();

      if (standingDoc.exists) {
        final statsData = standingDoc.data()!;
        print('[SUCCESS] Team statistics loaded from standings');
        return statsData;
      }

      print('[WARNING] No team stats found in standings for team $teamId');
      return null;
    } catch (e) {
      print('[ERROR] Error fetching team statistics: $e');
      return null;
    }
  }

  /// Calculate team stats from player data
  Future<Map<String, dynamic>?> _calculateTeamStatsFromPlayers(
    String teamId,
  ) async {
    try {
      final teamPlayers = await getTeamPlayers(teamId);

      if (teamPlayers.isEmpty) {
        print('[WARNING] No players found for team $teamId');
        return null;
      }

      final playerIds = teamPlayers.map((p) => p['id'] as String).toList();
      final statsResults = await getPlayersStatistics(playerIds);

      int totalGoals = 0;
      int totalAssists = 0;
      int totalPoints = 0;
      int totalAppearances = 0;

      for (final player in teamPlayers) {
        final playerId = player['id'] as String;
        final playerStats = statsResults[playerId];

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

      print(
        '[SUCCESS] Team statistics calculated from ${teamPlayers.length} players',
      );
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
  /// Firestore path: standings/{seasonId}/teams/{teamId}
  Future<List<Map<String, dynamic>>> getLeagueStandings({
    String? season,
  }) async {
    try {
      final targetSeason = season ?? currentSeason.value;
      if (targetSeason.isEmpty) {
        throw Exception(
          'Season not provided and currentSeason not yet initialized',
        );
      }

      print(
        '[INFO] DirectFirestoreService: Fetching league standings (season: $targetSeason)',
      );

      // Sanitize season ID for Firestore document ID (2024/25 -> 2024_25)
      final seasonId = targetSeason.replaceAll('/', '_');

      // Get standings from subcollection
      final snapshot = await _firestore
          .collection('standings')
          .doc(seasonId)
          .collection('teams')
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

  /// Get fixtures
  /// Firestore path: fixtures/{seasonId}/matches/{fixtureId}
  Future<List<Map<String, dynamic>>> getFixtures({
    String? season,
    int? gameweek,
    int? limit,
  }) async {
    try {
      final targetSeason = season ?? currentSeason.value;
      if (targetSeason.isEmpty) {
        throw Exception(
          'Season not provided and currentSeason not yet initialized',
        );
      }

      print(
        '[INFO] DirectFirestoreService: Fetching fixtures (season: $targetSeason${gameweek != null ? ', gameweek: $gameweek' : ''})',
      );

      // Sanitize season ID for Firestore document ID (2024/25 -> 2024_25)
      final seasonId = targetSeason.replaceAll('/', '_');

      Query query = _firestore
          .collection('fixtures')
          .doc(seasonId)
          .collection('matches');

      // Filter by gameweek if provided
      if (gameweek != null) {
        query = query.where('gameweek', isEqualTo: gameweek);
      } else {
        // Filter upcoming fixtures (kickoff > now)
        final now = DateTime.now().toIso8601String();
        query = query.where('kickoff', isGreaterThan: now);
      }

      // Order by kickoff time
      query = query.orderBy('kickoff');

      // Apply limit if provided
      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();

      final fixtures = snapshot.docs.map((doc) {
        final fixtureData = doc.data() as Map<String, dynamic>;
        fixtureData['id'] = doc.id;
        return fixtureData;
      }).toList();

      print('[SUCCESS] Loaded ${fixtures.length} fixtures');
      return fixtures;
    } catch (e) {
      print('[ERROR] Error fetching fixtures: $e');
      return [];
    }
  }

  /// Get upcoming fixtures (convenience method)
  Future<List<Map<String, dynamic>>> getUpcomingFixtures({
    int limit = 10,
  }) async {
    return await getFixtures(limit: limit);
  }

  /// Get fixtures by gameweek
  Future<List<Map<String, dynamic>>> getFixturesByGameweek(
    int gameweek, {
    String season = '2024/25',
  }) async {
    return await getFixtures(season: season, gameweek: gameweek);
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
  PremierLeaguePlayer? convertToPremierLeaguePlayer(
    Map<String, dynamic> playerData,
  ) {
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

  // ============================================================================
  // FORMATION METHODS
  // ============================================================================

  /// Get formations from Firestore
  Future<List<Map<String, dynamic>>> getFormations() async {
    try {
      print('[INFO] DirectFirestoreService: Fetching formations');

      final snapshot = await _firestore.collection('formations').get();

      if (snapshot.docs.isEmpty) {
        print('[WARNING] No formations found in Firestore');
        return [];
      }

      final formations = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      print('[SUCCESS] Loaded ${formations.length} formations');
      return formations;
    } catch (e) {
      print('[ERROR] Error fetching formations: $e');
      return [];
    }
  }

  /// Seed default formations if collection is empty
  Future<void> seedFormations() async {
    try {
      print('[INFO] DirectFirestoreService: Seeding default formations...');

      final formationsCollection = _firestore.collection('formations');
      final snapshot = await formationsCollection.limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        print('[INFO] Formations already exist, skipping seed');
        return;
      }

      final defaultFormations = [
        {
          'id': '4-4-2',
          'name': '4-4-2',
          'positions': {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
          'description': 'Classic balanced formation',
        },
        {
          'id': '4-3-3',
          'name': '4-3-3',
          'positions': {'GK': 1, 'DEF': 4, 'MID': 3, 'FWD': 3},
          'description': 'Attacking formation',
        },
        {
          'id': '3-4-3',
          'name': '3-4-3',
          'positions': {'GK': 1, 'DEF': 3, 'MID': 4, 'FWD': 3},
          'description': 'Aggressive attacking',
        },
        {
          'id': '3-5-2',
          'name': '3-5-2',
          'positions': {'GK': 1, 'DEF': 3, 'MID': 5, 'FWD': 2},
          'description': 'Midfield dominance',
        },
        {
          'id': '5-3-2',
          'name': '5-3-2',
          'positions': {'GK': 1, 'DEF': 5, 'MID': 3, 'FWD': 2},
          'description': 'Defensive solidarity',
        },
        {
          'id': '4-5-1',
          'name': '4-5-1',
          'positions': {'GK': 1, 'DEF': 4, 'MID': 5, 'FWD': 1},
          'description': 'Control the midfield',
        },
      ];

      final batch = _firestore.batch();

      for (final formation in defaultFormations) {
        final docRef = formationsCollection.doc(formation['id'] as String);
        batch.set(docRef, formation);
      }

      await batch.commit();
      print('[SUCCESS] Seeded ${defaultFormations.length} formations');
    } catch (e) {
      print('[ERROR] Error seeding formations: $e');
    }
  }

  /// Check and seed formations (convenience method)
  Future<void> checkAndSeedFormations() async {
    await seedFormations();
  }

  /// Helper to derive short name from full name if missing
  String _deriveShortName(String fullName) {
    final name = fullName.trim();

    // Static mapping for known teams
    final Map<String, String> teamMap = {
      'Arsenal': 'ARS',
      'Aston Villa': 'AVL',
      'Bournemouth': 'BOU',
      'Brentford': 'BRE',
      'Brighton': 'BHA',
      'Brighton & Hove Albion': 'BHA',
      'Burnley': 'BUR',
      'Chelsea': 'CHE',
      'Crystal Palace': 'CRY',
      'Everton': 'EVE',
      'Fulham': 'FUL',
      'Ipswich': 'IPS',
      'Ipswich Town': 'IPS',
      'Leeds': 'LEE',
      'Leeds United': 'LEE',
      'Leicester': 'LEI',
      'Leicester City': 'LEI',
      'Liverpool': 'LIV',
      'Luton': 'LUT',
      'Luton Town': 'LUT',
      'Man City': 'MCI',
      'Manchester City': 'MCI',
      'Man Utd': 'MUN',
      'Manchester United': 'MUN',
      'Newcastle': 'NEW',
      'Newcastle United': 'NEW',
      'Nottm Forest': 'NFO',
      'Nottingham Forest': 'NFO',
      'Sheffield Utd': 'SHU',
      'Sheffield United': 'SHU',
      'Southampton': 'SOU',
      'Spurs': 'TOT',
      'Tottenham': 'TOT',
      'Tottenham Hotspur': 'TOT',
      'West Ham': 'WHU',
      'West Ham United': 'WHU',
      'Wolves': 'WOL',
      'Wolverhampton Wanderers': 'WOL',
    };

    if (teamMap.containsKey(name)) {
      return teamMap[name]!;
    }

    // Fallback: First 3 chars
    if (name.length >= 3) {
      return name.substring(0, 3).toUpperCase();
    }

    return name.toUpperCase();
  }
}
