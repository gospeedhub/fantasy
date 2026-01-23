import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../constants/firestore_collections.dart';

/// Leaderboard entry model
class LeaderboardEntry {
  final String userId;
  final String displayName;
  final String? teamName;
  final String? photoURL;
  final int rank;
  final int points;
  final double? percentile;
  final Map<String, dynamic>? breakdown;
  final String category;

  LeaderboardEntry({
    required this.userId,
    required this.displayName,
    this.teamName,
    this.photoURL,
    required this.rank,
    required this.points,
    this.percentile,
    this.breakdown,
    required this.category,
  });

  factory LeaderboardEntry.fromMap(Map<String, dynamic> data, int rank, String category) {
    return LeaderboardEntry(
      userId: data['userId'] ?? '',
      displayName: data['displayName'] ?? 'Unknown User',
      teamName: data['teamName'],
      photoURL: data['photoURL'],
      rank: rank,
      points: data['totalPoints'] ?? data['points'] ?? 0,
      percentile: data['percentile']?.toDouble(),
      breakdown: data['pointsBreakdown'] ?? data['breakdown'],
      category: category,
    );
  }
}

/// Controller for managing leaderboards in admin panel
class LeaderboardsController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // State
  final RxString selectedCategory = 'seasonal'.obs;
  final RxInt selectedGameweek = 1.obs;
  final RxInt displayLimit = 25.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  
  // Engagement metric selection
  final RxString engagementMetric = 'duration'.obs; // 'duration', 'logins', 'avg', 'actions'

  // Data
  final RxList<LeaderboardEntry> entries = <LeaderboardEntry>[].obs;
  final RxInt totalUsers = 0.obs;
  final RxList<int> availableGameweeks = <int>[].obs;
  
  // Race condition prevention
  String _currentRequestId = '';
  int _requestCounter = 0;

  @override
  void onInit() {
    super.onInit();
    loadLeaderboard();
    _loadAvailableGameweeks();
  }

  /// Load available gameweeks from gameweekRankings collection
  Future<void> _loadAvailableGameweeks() async {
    try {
      final season = '2025/26';
      final safeSeason = season.replaceAll('/', '-');
      
      // Get all gameweek rankings documents
      final snapshot = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .get();

      final List<int> weeks = [];
      
      for (final doc in snapshot.docs) {
        // Document ID format: "{gameweek}_{season}"
        final docId = doc.id;
        if (docId.endsWith('_$safeSeason')) {
          final gameweekStr = docId.split('_').first;
          final gameweek = int.tryParse(gameweekStr);
          if (gameweek != null) {
            weeks.add(gameweek);
          }
        }
      }
      
      weeks.sort();
      availableGameweeks.value = weeks;
      
      if (weeks.isNotEmpty) {
        selectedGameweek.value = weeks.last;
      }
    } catch (e) {
      print('Error loading gameweeks: $e');
    }
  }

  /// Set leaderboard category
  void setCategory(String category) {
    if (selectedCategory.value == category) return;
    
    // Clear current data immediately to prevent showing wrong data
    entries.clear();
    totalUsers.value = 0;
    errorMessage.value = '';
    
    // Generate new request ID to invalidate any pending requests
    _requestCounter++;
    _currentRequestId = '${category}_$_requestCounter';
    
    selectedCategory.value = category;
    loadLeaderboard();
  }

  /// Set gameweek for gameweek leaderboard
  void setGameweek(int gameweek) {
    if (selectedGameweek.value == gameweek) return;
    selectedGameweek.value = gameweek;
    if (selectedCategory.value == 'gameweek') {
      loadLeaderboard();
    }
  }

  /// Set display limit
  void setDisplayLimit(int limit) {
    if (displayLimit.value == limit) return;
    displayLimit.value = limit;
    loadLeaderboard();
  }
  
  /// Set engagement metric
  void setEngagementMetric(String metric) {
    if (engagementMetric.value == metric) return;
    engagementMetric.value = metric;
    if (selectedCategory.value == 'engagement') {
      loadLeaderboard();
    }
  }

  /// Load leaderboard based on selected category
  Future<void> loadLeaderboard() async {
    // Generate request ID for this specific load operation
    final requestId = '${selectedCategory.value}_${++_requestCounter}';
    _currentRequestId = requestId;
    
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      // Clear entries immediately when starting new load
      entries.clear();
      totalUsers.value = 0;

      switch (selectedCategory.value) {
        case 'seasonal':
          await _loadSeasonalRankings(requestId);
          break;
        case 'gameweek':
          await _loadGameweekRankings(requestId);
          break;
        case 'predictions':
          await _loadPredictionRankings(requestId);
          break;
        case 'referrals':
          await _loadReferralRankings(requestId);
          break;
        case 'engagement':
          await _loadEngagementRankings(requestId);
          break;
        default:
          await _loadSeasonalRankings(requestId);
      }
    } catch (e) {
      // Only update error if this is still the current request
      if (_currentRequestId == requestId) {
        errorMessage.value = 'Failed to load leaderboard: ${e.toString()}';
        entries.clear();
      }
      print('Error loading leaderboard: $e');
    } finally {
      // Only update loading state if this is still the current request
      if (_currentRequestId == requestId) {
        isLoading.value = false;
      }
    }
  }

  /// Load seasonal rankings from seasonalRankings collection
  /// Uses same logic as dashboard top users widget
  Future<void> _loadSeasonalRankings(String requestId) async {
    try {
      // Get current season (default to 2025/26)
      final season = '2025/26';
      final safeSeason = season.replaceAll('/', '-');
      
      // Get seasonal rankings document
      final doc = await _firestore
          .collection(FirestoreCollections.seasonalRankings)
          .doc(safeSeason)
          .get();

      if (!doc.exists) {
        entries.value = [];
        totalUsers.value = 0;
        return;
      }

      final data = doc.data();
      final rankingsList = (data?['rankings'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      
      // Get all user IDs to fetch profiles in batch
      final userIds = rankingsList
          .take(displayLimit.value)
          .map((r) => r['userId'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      
      // Batch fetch user profiles
      final userProfiles = <String, Map<String, dynamic>>{};
      if (userIds.isNotEmpty) {
        final userDocs = await Future.wait(
          userIds.map((userId) => _firestore
              .collection(FirestoreCollections.users)
              .doc(userId)
              .get()),
        );
        
        for (final userDoc in userDocs) {
          if (userDoc.exists) {
            final userId = userDoc.id;
            userProfiles[userId] = userDoc.data() ?? {};
          }
        }
      }
      
      final List<LeaderboardEntry> rankings = [];
      
      for (int i = 0; i < rankingsList.length && i < displayLimit.value; i++) {
        final rankingData = rankingsList[i];
        final userId = rankingData['userId'] as String? ?? '';
        if (userId.isEmpty) continue;
        
        final userProfile = userProfiles[userId] ?? {};
        final currentRank = (rankingData['rank'] as num?)?.toInt() ?? (i + 1);
        
        rankings.add(LeaderboardEntry.fromMap({
          'userId': userId,
          'displayName': userProfile['displayName'] ?? 
                         rankingData['displayName'] ?? 
                         'Unknown User',
          'teamName': userProfile['teamName'] ?? 
                     rankingData['teamName'],
          'photoURL': userProfile['photoURL'] ?? 
                     rankingData['photoURL'],
          'totalPoints': rankingData['totalSeasonPoints'] as int? ??
                        rankingData['seasonPoints'] as int? ??
                        rankingData['totalPoints'] as int? ??
                        rankingData['points'] as int? ??
                        0,
          'pointsBreakdown': rankingData['pointsBreakdown'],
        }, currentRank, 'seasonal'));
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId && selectedCategory.value == 'seasonal') {
        entries.value = rankings;
        totalUsers.value = rankingsList.length;
      }
    } catch (e) {
      throw Exception('Failed to load seasonal rankings: $e');
    }
  }

  /// Load gameweek rankings from gameweekRankings collection
  Future<void> _loadGameweekRankings(String requestId) async {
    try {
      // Get current season (default to 2025/26)
      final season = '2025/26';
      final safeSeason = season.replaceAll('/', '-');
      final docId = '${selectedGameweek.value}_$safeSeason';
      
      // Get gameweek rankings document
      final doc = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .doc(docId)
          .get();

      if (!doc.exists) {
        entries.value = [];
        totalUsers.value = 0;
        return;
      }

      final data = doc.data();
      final rankingsList = data?['rankings'] as List<dynamic>? ?? [];
      
      final List<LeaderboardEntry> rankings = [];
      
      for (int i = 0; i < rankingsList.length && i < displayLimit.value; i++) {
        final rankingData = rankingsList[i] as Map<String, dynamic>;
        
        rankings.add(LeaderboardEntry.fromMap({
          'userId': rankingData['userId'] ?? '',
          'displayName': rankingData['displayName'] ?? 'Unknown User',
          'teamName': rankingData['teamName'],
          'photoURL': rankingData['photoURL'],
          'points': rankingData['gameweekPoints'] ?? rankingData['points'] ?? 0,
          'breakdown': rankingData,
        }, rankingData['rank'] ?? (i + 1), 'gameweek'));
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId && selectedCategory.value == 'gameweek') {
        entries.value = rankings;
        totalUsers.value = rankingsList.length;
      }
    } catch (e) {
      throw Exception('Failed to load gameweek rankings: $e');
    }
  }

  /// Load prediction rankings - optimized with batch fetching
  Future<void> _loadPredictionRankings(String requestId) async {
    try {
      // Get all predictions in one query
      final predictionsSnapshot = await _firestore
          .collection(FirestoreCollections.weeklyMatchPredictions)
          .get();

      // Aggregate prediction points by user
      final Map<String, Map<String, dynamic>> userPredictions = {};

      for (final doc in predictionsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] as String?;
        if (userId == null || userId.isEmpty) continue;

        if (!userPredictions.containsKey(userId)) {
          userPredictions[userId] = {
            'userId': userId,
            'totalPoints': 0,
            'correctPredictions': 0,
            'totalPredictions': 0,
          };
        }

        final isCorrect = data['isCorrect'] == true;
        final points = (data['pointsAwarded'] as num?)?.toInt() ?? 0;
        
        userPredictions[userId]!['totalPoints'] = 
            (userPredictions[userId]!['totalPoints'] as int) + points;
        userPredictions[userId]!['totalPredictions'] = 
            (userPredictions[userId]!['totalPredictions'] as int) + 1;
        if (isCorrect) {
          userPredictions[userId]!['correctPredictions'] = 
              (userPredictions[userId]!['correctPredictions'] as int) + 1;
        }
      }

      // Sort by points descending before fetching user profiles
      final sortedUserIds = userPredictions.keys.toList()
        ..sort((a, b) => (userPredictions[b]!['totalPoints'] as int)
            .compareTo(userPredictions[a]!['totalPoints'] as int));
      
      // Take only top N users for batch fetching
      final topUserIds = sortedUserIds.take(displayLimit.value).toList();
      
      // Batch fetch user profiles in parallel
      final userProfiles = <String, Map<String, dynamic>>{};
      if (topUserIds.isNotEmpty) {
        final userDocs = await Future.wait(
          topUserIds.map((userId) => _firestore
              .collection(FirestoreCollections.users)
              .doc(userId)
              .get()),
        );
        
        for (final userDoc in userDocs) {
          if (userDoc.exists) {
            final userId = userDoc.id;
            userProfiles[userId] = userDoc.data() ?? {};
          }
        }
      }

      // Create entries
      final List<LeaderboardEntry> rankings = [];
      for (int i = 0; i < topUserIds.length; i++) {
        final userId = topUserIds[i];
        final predictionData = userPredictions[userId]!;
        final userProfile = userProfiles[userId] ?? {};
        
        rankings.add(LeaderboardEntry.fromMap({
          'userId': userId,
          'displayName': userProfile['displayName'] ?? 'Unknown User',
          'teamName': userProfile['teamName'],
          'photoURL': userProfile['photoURL'],
          'points': predictionData['totalPoints'] as int,
          'breakdown': {
            'correctPredictions': predictionData['correctPredictions'],
            'totalPredictions': predictionData['totalPredictions'],
            'accuracy': predictionData['totalPredictions'] > 0
                ? (predictionData['correctPredictions'] as int) / 
                  (predictionData['totalPredictions'] as int) * 100
                : 0.0,
          },
        }, i + 1, 'predictions'));
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId && selectedCategory.value == 'predictions') {
        entries.value = rankings;
        totalUsers.value = userPredictions.length;
      }
    } catch (e) {
      throw Exception('Failed to load prediction rankings: $e');
    }
  }

  /// Load referral rankings - optimized with batch fetching
  /// Uses userPoints collection where referralPoints are stored in pointsBreakdown
  Future<void> _loadReferralRankings(String requestId) async {
    try {
      // Get all users with referral points from userPoints collection
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .get();

      // First pass: collect users with referral points
      final Map<String, Map<String, dynamic>> referralUsersMap = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final userId = doc.id;
        final pointsBreakdown = data['pointsBreakdown'] as Map<String, dynamic>?;
        final referralPoints = pointsBreakdown?['referralPoints'] as int? ?? 0;
        
        // Only include users with referral points > 0
        if (referralPoints <= 0) continue;

        referralUsersMap[userId] = {
          'userId': userId,
          'points': referralPoints,
          'displayName': data['displayName'],
          'teamName': data['teamName'],
          'photoURL': data['photoURL'],
        };
      }

      // Get all referrals in one query for counting
      final referralsSnapshot = await _firestore
          .collection(FirestoreCollections.referrals)
          .get();
      
      // Count referrals per user
      final Map<String, int> referralCounts = {};
      for (final doc in referralsSnapshot.docs) {
        final data = doc.data();
        final referrerId = data['referrerId'] as String?;
        if (referrerId != null && referralUsersMap.containsKey(referrerId)) {
          referralCounts[referrerId] = (referralCounts[referrerId] ?? 0) + 1;
        }
      }

      // Add referral counts to user data
      for (final userId in referralUsersMap.keys) {
        referralUsersMap[userId]!['totalReferrals'] = referralCounts[userId] ?? 0;
      }

      // Sort by referral points descending, then by total referrals
      final sortedUsers = referralUsersMap.values.toList()
        ..sort((a, b) {
          final pointsCompare = (b['points'] as int).compareTo(a['points'] as int);
          if (pointsCompare != 0) return pointsCompare;
          return (b['totalReferrals'] as int).compareTo(a['totalReferrals'] as int);
        });

      // Take top N users for batch fetching profiles and network data
      final topUsers = sortedUsers.take(displayLimit.value).toList();
      final userIds = topUsers.map((u) => u['userId'] as String).toList();

      // Batch fetch user profiles and referral hierarchies in parallel
      final userProfiles = <String, Map<String, dynamic>>{};
      final networkSizes = <String, Map<String, int>>{};
      
      if (userIds.isNotEmpty) {
        final userDocs = await Future.wait(
          userIds.map((userId) => _firestore
              .collection(FirestoreCollections.users)
              .doc(userId)
              .get()),
        );
        
        final hierarchyDocs = await Future.wait(
          userIds.map((userId) => _firestore
              .collection(FirestoreCollections.referralHierarchy)
              .doc(userId)
              .get()),
        );
        
        for (final userDoc in userDocs) {
          if (userDoc.exists) {
            final userId = userDoc.id;
            userProfiles[userId] = userDoc.data() ?? {};
          }
        }
        
        for (final hierarchyDoc in hierarchyDocs) {
          if (hierarchyDoc.exists) {
            final userId = hierarchyDoc.id;
            final data = hierarchyDoc.data();
            final level1 = (data?['level1'] as List<dynamic>?)?.length ?? 0;
            final level2 = (data?['level2'] as List<dynamic>?)?.length ?? 0;
            final level3 = (data?['level3'] as List<dynamic>?)?.length ?? 0;
            final totalNetwork = (data?['totalNetwork'] as num?)?.toInt() ?? 0;
            
            networkSizes[userId] = {
              'level1': level1,
              'level2': level2,
              'level3': level3,
              'total': totalNetwork,
            };
          }
        }
      }

      // Create entries
      final List<LeaderboardEntry> rankings = [];
      for (int i = 0; i < topUsers.length; i++) {
        final user = topUsers[i];
        final userId = user['userId'] as String;
        final userProfile = userProfiles[userId] ?? {};
        final networkData = networkSizes[userId] ?? {
          'level1': 0,
          'level2': 0,
          'level3': 0,
          'total': 0,
        };
        
        rankings.add(LeaderboardEntry.fromMap({
          'userId': userId,
          'displayName': userProfile['displayName'] ?? 
                         user['displayName'] ?? 
                         'Unknown User',
          'teamName': null, // Don't show team name for referrals
          'photoURL': userProfile['photoURL'] ?? 
                     user['photoURL'],
          'points': user['points'] as int,
          'breakdown': {
            'totalReferrals': user['totalReferrals'] as int,
            'level1': networkData['level1'] ?? 0,
            'level2': networkData['level2'] ?? 0,
            'level3': networkData['level3'] ?? 0,
            'totalNetwork': networkData['total'] ?? 0,
          },
        }, i + 1, 'referrals'));
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId && selectedCategory.value == 'referrals') {
        entries.value = rankings;
        totalUsers.value = sortedUsers.length;
      }
    } catch (e) {
      throw Exception('Failed to load referral rankings: $e');
    }
  }

  /// Load engagement rankings - fetches directly from Firestore
  Future<void> _loadEngagementRankings(String requestId) async {
    try {
      // Get all sessions from userSessions collection
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .get();

      // Aggregate engagement data by user
      final Map<String, Map<String, dynamic>> userEngagement = {};

      for (final doc in sessionsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] as String?;
        if (userId == null || userId.isEmpty) continue;

        if (!userEngagement.containsKey(userId)) {
          userEngagement[userId] = {
            'userId': userId,
            'sessionCount': 0,
            'totalDurationSeconds': 0,
            'totalActions': 0,
            'sessionDurations': <int>[],
          };
        }

        final duration = (data['durationSeconds'] as num?)?.toInt() ?? 0;
        final actions = (data['totalActions'] as num?)?.toInt() ?? 0;
        
        userEngagement[userId]!['sessionCount'] = 
            (userEngagement[userId]!['sessionCount'] as int) + 1;
        userEngagement[userId]!['totalDurationSeconds'] = 
            (userEngagement[userId]!['totalDurationSeconds'] as int) + duration;
        userEngagement[userId]!['totalActions'] = 
            (userEngagement[userId]!['totalActions'] as int) + actions;
        (userEngagement[userId]!['sessionDurations'] as List<int>).add(duration);
      }

      // Calculate average session duration for each user
      for (final userId in userEngagement.keys) {
        final sessionCount = userEngagement[userId]!['sessionCount'] as int;
        userEngagement[userId]!['avgSessionSeconds'] = 
            sessionCount > 0 ? (userEngagement[userId]!['totalDurationSeconds'] as int) ~/ sessionCount : 0;
      }

      // Get metric value for sorting
      int getMetricValue(Map<String, dynamic> user) {
        switch (engagementMetric.value) {
          case 'duration':
            return user['totalDurationSeconds'] as int;
          case 'logins':
            return user['sessionCount'] as int;
          case 'avg':
            return user['avgSessionSeconds'] as int;
          case 'actions':
            return user['totalActions'] as int;
          default:
            return user['totalDurationSeconds'] as int;
        }
      }

      // Sort by selected metric
      final sortedUsers = userEngagement.values.toList()
        ..sort((a, b) => getMetricValue(b).compareTo(getMetricValue(a)));

      // Take top N users for batch fetching profiles
      final topUsers = sortedUsers.take(displayLimit.value).toList();
      final userIds = topUsers.map((u) => u['userId'] as String).toList();

      // Batch fetch user profiles in parallel
      final userProfiles = <String, Map<String, dynamic>>{};
      if (userIds.isNotEmpty) {
        final userDocs = await Future.wait(
          userIds.map((userId) => _firestore
              .collection(FirestoreCollections.users)
              .doc(userId)
              .get()),
        );
        
        for (final userDoc in userDocs) {
          if (userDoc.exists) {
            final userId = userDoc.id;
            userProfiles[userId] = userDoc.data() ?? {};
          }
        }
      }

      // Create entries
      final List<LeaderboardEntry> rankings = [];
      for (int i = 0; i < topUsers.length; i++) {
        final user = topUsers[i];
        final userId = user['userId'] as String;
        final userProfile = userProfiles[userId] ?? {};
        final metricValue = getMetricValue(user);
        
        rankings.add(LeaderboardEntry.fromMap({
          'userId': userId,
          'displayName': userProfile['displayName'] ?? 'Unknown User',
          'teamName': userProfile['teamName'],
          'photoURL': userProfile['photoURL'],
          'points': metricValue, // Use metric value as points for display
          'breakdown': {
            'sessionCount': user['sessionCount'] as int,
            'totalDurationSeconds': user['totalDurationSeconds'] as int,
            'avgSessionSeconds': user['avgSessionSeconds'] as int,
            'totalActions': user['totalActions'] as int,
            'metric': engagementMetric.value,
          },
        }, i + 1, 'engagement'));
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId && selectedCategory.value == 'engagement') {
        entries.value = rankings;
        totalUsers.value = sortedUsers.length;
      }
    } catch (e) {
      throw Exception('Failed to load engagement rankings: $e');
    }
  }

  /// Refresh leaderboard
  Future<void> refresh() async {
    await loadLeaderboard();
  }
}

