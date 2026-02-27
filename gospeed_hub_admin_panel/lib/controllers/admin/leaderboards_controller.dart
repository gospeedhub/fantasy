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

  factory LeaderboardEntry.fromMap(
    Map<String, dynamic> data,
    int rank,
    String category,
  ) {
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
  final RxString engagementMetric =
      'duration'.obs; // 'duration', 'logins', 'avg', 'actions'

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

      // Get all user IDs to fetch profiles in batch ONLY if they are not already in ranking data
      final userIdsToFetch = <String>[];
      for (final r in rankingsList.take(displayLimit.value)) {
        final userId = r['userId'] as String? ?? '';
        if (userId.isEmpty) continue;

        // If display name or photo is missing, we fetch the profile
        if (r['displayName'] == null || r['photoURL'] == null) {
          userIdsToFetch.add(userId);
        }
      }

      // Batch fetch missing user profiles
      final userProfiles = <String, Map<String, dynamic>>{};
      if (userIdsToFetch.isNotEmpty) {
        final userDocs = await Future.wait(
          userIdsToFetch.map(
            (userId) => _firestore
                .collection(FirestoreCollections.users)
                .doc(userId)
                .get(),
          ),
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

        rankings.add(
          LeaderboardEntry.fromMap(
            {
              'userId': userId,
              'displayName':
                  userProfile['displayName'] ??
                  rankingData['displayName'] ??
                  'Unknown User',
              'teamName': userProfile['teamName'] ?? rankingData['teamName'],
              'photoURL': userProfile['photoURL'] ?? rankingData['photoURL'],
              'totalPoints':
                  rankingData['totalSeasonPoints'] as int? ??
                  rankingData['seasonPoints'] as int? ??
                  rankingData['totalPoints'] as int? ??
                  rankingData['points'] as int? ??
                  0,
              'pointsBreakdown': rankingData['pointsBreakdown'],
            },
            currentRank,
            'seasonal',
          ),
        );
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId &&
          selectedCategory.value == 'seasonal') {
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

        rankings.add(
          LeaderboardEntry.fromMap(
            {
              'userId': rankingData['userId'] ?? '',
              'displayName': rankingData['displayName'] ?? 'Unknown User',
              'teamName': rankingData['teamName'],
              'photoURL': rankingData['photoURL'],
              'points':
                  rankingData['gameweekPoints'] ?? rankingData['points'] ?? 0,
              'breakdown': rankingData,
            },
            rankingData['rank'] ?? (i + 1),
            'gameweek',
          ),
        );
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId &&
          selectedCategory.value == 'gameweek') {
        entries.value = rankings;
        totalUsers.value = rankingsList.length;
      }
    } catch (e) {
      throw Exception('Failed to load gameweek rankings: $e');
    }
  }

  /// Load prediction rankings - optimized with targeted query
  Future<void> _loadPredictionRankings(String requestId) async {
    try {
      // Get top users with prediction points from userPoints collection using targeted query
      // This is much more efficient than fetching all individual predictions
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .where('pointsBreakdown.predictionPoints', isGreaterThan: 0)
          .orderBy('pointsBreakdown.predictionPoints', descending: true)
          .limit(displayLimit.value)
          .get();

      final List<LeaderboardEntry> rankings = [];

      for (int i = 0; i < snapshot.docs.length; i++) {
        final doc = snapshot.docs[i];
        final data = doc.data();
        final pointsBreakdown =
            data['pointsBreakdown'] as Map<String, dynamic>?;

        rankings.add(
          LeaderboardEntry.fromMap(
            {
              'userId': doc.id,
              'displayName': data['displayName'] ?? 'Unknown User',
              'teamName': data['teamName'],
              'photoURL': data['photoURL'],
              'points': pointsBreakdown?['predictionPoints'] as int? ?? 0,
              'breakdown': {
                'totalPoints':
                    pointsBreakdown?['predictionPoints'] as int? ?? 0,
                // These details were available in the expensive version,
                // but for a summary leaderboard, the points are usually enough.
                // If needed, we could fetch detailed prediction counts in a smaller batch.
              },
            },
            i + 1,
            'predictions',
          ),
        );
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId &&
          selectedCategory.value == 'predictions') {
        entries.value = rankings;
        // Approximation or we could use a count() query if we really need the total
        totalUsers.value = rankings.length;
      }
    } catch (e) {
      throw Exception('Failed to load prediction rankings: $e');
    }
  }

  /// Load referral rankings - optimized with targeted query and batch fetching
  /// Uses userPoints collection where referralPoints are stored in pointsBreakdown
  Future<void> _loadReferralRankings(String requestId) async {
    try {
      // Get top users with referral points from userPoints collection using targeted query
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .where('pointsBreakdown.referralPoints', isGreaterThan: 0)
          .orderBy('pointsBreakdown.referralPoints', descending: true)
          .limit(displayLimit.value)
          .get();

      final List<String> userIds = snapshot.docs.map((doc) => doc.id).toList();

      if (userIds.isEmpty) {
        if (_currentRequestId == requestId &&
            selectedCategory.value == 'referrals') {
          entries.value = [];
          totalUsers.value = 0;
        }
        return;
      }

      // First pass: collect user data from userPoints
      final Map<String, Map<String, dynamic>> referralUsersMap = {};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final userId = doc.id;
        final pointsBreakdown =
            data['pointsBreakdown'] as Map<String, dynamic>?;

        referralUsersMap[userId] = {
          'userId': userId,
          'points': pointsBreakdown?['referralPoints'] as int? ?? 0,
          'displayName': data['displayName'],
          'teamName': data['teamName'],
          'photoURL': data['photoURL'],
        };
      }

      // Batch fetch user profiles and referral hierarchies in parallel
      final userProfiles = <String, Map<String, dynamic>>{};
      final networkSizes = <String, Map<String, int>>{};

      final userDocs = await Future.wait(
        userIds.map(
          (userId) => _firestore
              .collection(FirestoreCollections.users)
              .doc(userId)
              .get(),
        ),
      );

      final hierarchyDocs = await Future.wait(
        userIds.map(
          (userId) => _firestore
              .collection(FirestoreCollections.referralHierarchy)
              .doc(userId)
              .get(),
        ),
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

      // Create entries
      final List<LeaderboardEntry> rankings = [];
      for (int i = 0; i < userIds.length; i++) {
        final userId = userIds[i];
        final user = referralUsersMap[userId]!;
        final userProfile = userProfiles[userId] ?? {};
        final networkData =
            networkSizes[userId] ??
            {'level1': 0, 'level2': 0, 'level3': 0, 'total': 0};

        rankings.add(
          LeaderboardEntry.fromMap(
            {
              'userId': userId,
              'displayName':
                  userProfile['displayName'] ??
                  user['displayName'] ??
                  'Unknown User',
              'teamName': null,
              'photoURL': userProfile['photoURL'] ?? user['photoURL'],
              'points': user['points'] as int,
              'breakdown': {
                'totalReferrals':
                    networkData['level1'] ??
                    0, // Using level1 as primary metric
                'level1': networkData['level1'] ?? 0,
                'level2': networkData['level2'] ?? 0,
                'level3': networkData['level3'] ?? 0,
                'totalNetwork': networkData['total'] ?? 0,
              },
            },
            i + 1,
            'referrals',
          ),
        );
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId &&
          selectedCategory.value == 'referrals') {
        entries.value = rankings;
        // Approximation for total users for simplicity in this optimization phase
        totalUsers.value = rankings.length;
      }
    } catch (e) {
      throw Exception('Failed to load referral rankings: $e');
    }
  }

  /// Load engagement rankings - optimized with limits
  Future<void> _loadEngagementRankings(String requestId) async {
    try {
      // Optimization: Fetch only recent sessions instead of the entire collection
      // This still allows calculating a representative engagement leaderboard
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .orderBy('startedAt', descending: true)
          .limit(2000) // Limit to 2000 most recent sessions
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
        (userEngagement[userId]!['sessionDurations'] as List<int>).add(
          duration,
        );
      }

      // Calculate average session duration for each user
      for (final userId in userEngagement.keys) {
        final sessionCount = userEngagement[userId]!['sessionCount'] as int;
        userEngagement[userId]!['avgSessionSeconds'] = sessionCount > 0
            ? (userEngagement[userId]!['totalDurationSeconds'] as int) ~/
                  sessionCount
            : 0;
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
          userIds.map(
            (userId) => _firestore
                .collection(FirestoreCollections.users)
                .doc(userId)
                .get(),
          ),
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

        rankings.add(
          LeaderboardEntry.fromMap(
            {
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
            },
            i + 1,
            'engagement',
          ),
        );
      }

      // Only update if this is still the current request
      if (_currentRequestId == requestId &&
          selectedCategory.value == 'engagement') {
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
