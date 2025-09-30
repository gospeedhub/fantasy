import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'dart:async';
import '../services/api_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../services/unified_points_service.dart';
import '../constants/firestore_collections.dart';
import 'weekly_performance_controller.dart';

/// Fantasy ranking data model
class FantasyRanking {
  final String userId;
  final String userDisplayName;
  final String teamName;
  final int rank;
  final int totalPoints;
  final int gameweekPoints;
  final String season;
  final int gameweek;
  final DateTime lastUpdated;
  final bool rankChanged;
  final bool pointsChanged;

  FantasyRanking({
    required this.userId,
    required this.userDisplayName,
    required this.teamName,
    required this.rank,
    required this.totalPoints,
    required this.gameweekPoints,
    required this.season,
    required this.gameweek,
    required this.lastUpdated,
    required this.rankChanged,
    required this.pointsChanged,
  });

  factory FantasyRanking.fromMap(Map<String, dynamic> map) {
    return FantasyRanking(
      userId: map['userId'] ?? '',
      userDisplayName: map['userDisplayName'] ?? map['displayName'] ?? 'Unknown User',
      teamName: map['teamName'] ?? 'Unknown Team',
      rank: map['rank'] ?? 0,
      totalPoints:
          map['totalSeasonPoints'] ??
          map['totalPoints'] ??
          0, // Use totalSeasonPoints for seasonal, totalPoints for weekly
      gameweekPoints:
          map['gameweekPoints'] ??
          map['totalPoints'] ??
          0, // Use correct field for gameweek points
      season: map['season'] ?? '',
      gameweek: map['gameweek'] ?? 0,
      lastUpdated:
          _parseDateTime(map['processedAt'] ?? map['addedAt']) ??
          DateTime.now(),
      rankChanged: map['rankChanged'] ?? false,
      pointsChanged: map['pointsChanged'] ?? false,
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    if (value.runtimeType.toString().contains('Timestamp')) {
      try {
        return value.toDate();
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  FantasyRanking copyWith({
    String? userId,
    String? userDisplayName,
    String? teamName,
    int? rank,
    int? totalPoints,
    int? gameweekPoints,
    String? season,
    int? gameweek,
    DateTime? lastUpdated,
    bool? rankChanged,
    bool? pointsChanged,
  }) {
    return FantasyRanking(
      userId: userId ?? this.userId,
      userDisplayName: userDisplayName ?? this.userDisplayName,
      teamName: teamName ?? this.teamName,
      rank: rank ?? this.rank,
      totalPoints: totalPoints ?? this.totalPoints,
      gameweekPoints: gameweekPoints ?? this.gameweekPoints,
      season: season ?? this.season,
      gameweek: gameweek ?? this.gameweek,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      rankChanged: rankChanged ?? this.rankChanged,
      pointsChanged: pointsChanged ?? this.pointsChanged,
    );
  }
}

/// Rank change animation data
class RankChange {
  final String userId;
  final String userDisplayName;
  final int oldRank;
  final int newRank;
  final DateTime timestamp;
  final String changeType; // 'up', 'down', 'same'

  RankChange({
    required this.userId,
    required this.userDisplayName,
    required this.oldRank,
    required this.newRank,
    required this.timestamp,
    required this.changeType,
  });
}

/// Firebase Fantasy Rankings Controller with real-time data management
class FirebaseFantasyRankingsController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ApiService _apiService = ApiService();
  
  // Unified points service for new data source
  UnifiedPointsService? _unifiedPointsService;

  // Observable data
  final RxList<FantasyRanking> _weeklyRankings = <FantasyRanking>[].obs;
  final RxList<FantasyRanking> _seasonalRankings = <FantasyRanking>[].obs;
  final RxMap<String, FantasyRanking> _userRankings =
      <String, FantasyRanking>{}.obs;
  final RxList<RankChange> _recentChanges = <RankChange>[].obs;
  final RxBool _isConnected = true.obs;
  final RxBool _isInitialized = false.obs;
  final RxBool _isWeeklyLoading = true.obs;
  final RxBool _isSeasonalLoading = true.obs;
  final RxString _lastUpdateTime = ''.obs;
  final RxInt _totalUpdates = 0.obs;
  final RxInt _currentGameweek = 1.obs;
  final RxString _currentSeason = '2025/26'.obs;
  final RxList<int> _availableGameweeks = <int>[].obs;

  // Stream subscriptions
  StreamSubscription? _weeklyRankingsSubscription;
  StreamSubscription? _seasonalRankingsSubscription;

  // Getters
  List<FantasyRanking> get weeklyRankings => _weeklyRankings;
  List<FantasyRanking> get seasonalRankings => _seasonalRankings;
  Map<String, FantasyRanking> get userRankings => _userRankings;
  List<RankChange> get recentChanges => _recentChanges;
  bool get isConnected => _isConnected.value;
  bool get isInitialized => _isInitialized.value;
  bool get isWeeklyLoading => _isWeeklyLoading.value;
  bool get isSeasonalLoading => _isSeasonalLoading.value;
  String get lastUpdateTime => _lastUpdateTime.value;
  int get totalUpdates => _totalUpdates.value;
  int get currentGameweek => _currentGameweek.value;
  String get currentSeason => _currentSeason.value;

  @override
  void onInit() {
    super.onInit();
    debugPrint('[INFO] FirebaseFantasyRankingsController: Initializing...');
    
    // Initialize unified points service
    _initializeUnifiedPointsService();
    

    // Try to get current gameweek from existing WeeklyPerformanceController first
    _tryGetCurrentGameweekFromExistingController();

    // Initialize rankings asynchronously
    _initializeRankings();
  }

  /// Initialize unified points service
  void _initializeUnifiedPointsService() {
    try {
      _unifiedPointsService = Get.find<UnifiedPointsService>();
      debugPrint('[INFO] FirebaseFantasyRankingsController: UnifiedPointsService found');
    } catch (e) {
      debugPrint('[INFO] FirebaseFantasyRankingsController: UnifiedPointsService not available yet');
    }
  }

  /// Try to get current gameweek from existing WeeklyPerformanceController
  void _tryGetCurrentGameweekFromExistingController() {
    try {
      final weeklyController = Get.find<WeeklyPerformanceController>();
      if (weeklyController.currentGameweek.value > 0) {
        _currentGameweek.value = weeklyController.currentGameweek.value;
        debugPrint(
          '[SUCCESS] FirebaseFantasyRankingsController: Got current gameweek from WeeklyPerformanceController: ${_currentGameweek.value}',
        );
      } else {
        // If WeeklyPerformanceController exists but currentGameweek is 0, load it
        debugPrint(
          '[INFO] FirebaseFantasyRankingsController: WeeklyPerformanceController found but currentGameweek is 0, loading...',
        );
        loadCurrentGameweekFromWeeklyController();
      }
    } catch (e) {
      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: WeeklyPerformanceController not found, will load current gameweek from API',
      );
    }
  }

  /// Load current gameweek from WeeklyPerformanceController
  Future<void> loadCurrentGameweekFromWeeklyController() async {
    try {
      final weeklyController = Get.find<WeeklyPerformanceController>();
      await weeklyController.loadCurrentGameweek();
      if (weeklyController.currentGameweek.value > 0) {
        _currentGameweek.value = weeklyController.currentGameweek.value;
        debugPrint(
          '[SUCCESS] FirebaseFantasyRankingsController: Loaded current gameweek from WeeklyPerformanceController: ${_currentGameweek.value}',
        );
      }
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to load current gameweek from WeeklyPerformanceController: $e',
      );
    }
  }

  @override
  void onClose() {
    debugPrint('[INFO] FirebaseFantasyRankingsController: Disposing...');
    _weeklyRankingsSubscription?.cancel();
    _seasonalRankingsSubscription?.cancel();
    super.onClose();
  }

  /// Initialize rankings with real-time listeners
  Future<void> _initializeRankings() async {
    try {
      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: Setting up real-time listeners...',
      );

      // Load current gameweek first
      await loadCurrentGameweek();

      // Discover available gameweeks from Firebase data
      await discoverAvailableGameweeks();

      // Discover available seasonal data from Firebase
      await discoverAvailableSeasonalData();

      // Set up weekly rankings listener
      _setupWeeklyRankingsListener();

      // Set up seasonal rankings listener
      _setupSeasonalRankingsListener();

      _isInitialized.value = true;
      debugPrint(
        '[SUCCESS] FirebaseFantasyRankingsController: Real-time listeners established',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to initialize - $e',
      );
      _isConnected.value = false;
    }
  }

  /// Load current gameweek from Firestore (updated daily by cron job)
  Future<void> loadCurrentGameweek() async {
    try {
      debugPrint('[INFO] FirebaseFantasyRankingsController: Loading current gameweek...');
      
      // Try GameweekFirestoreService first (most reliable)
      try {
        final gameweekService = Get.find<GameweekFirestoreService>();
        final firestoreGameweek = await gameweekService.loadCurrentGameweek();
        
        if (firestoreGameweek > 0) {
          _currentGameweek.value = firestoreGameweek;
          _currentSeason.value = gameweekService.currentSeason;
          debugPrint('[SUCCESS] FirebaseFantasyRankingsController: Current gameweek loaded from Firestore: $firestoreGameweek');
          return;
        }
      } catch (e) {
        debugPrint('[WARNING] FirebaseFantasyRankingsController: GameweekFirestoreService failed: $e');
      }
      
      // Fallback: Discover available gameweeks and use the latest one
      await discoverAvailableGameweeks();
      
      if (_availableGameweeks.isNotEmpty) {
        final latestGameweek = _availableGameweeks.last;
        _currentGameweek.value = latestGameweek;
        _currentSeason.value = '2025/26'; // Use the season we have data for
        debugPrint('[SUCCESS] FirebaseFantasyRankingsController: Using latest available gameweek: $latestGameweek');
        return;
      }
      
      // Fallback: Try internal API
      try {
        final response = await _apiService.get('/api/weekly/current-gameweek');
        if (response.success == true) {
          final newGameweek = response.data['current'] ?? 1;
          _currentGameweek.value = newGameweek;
          debugPrint(
            '[SUCCESS] FirebaseFantasyRankingsController: Current gameweek loaded from internal API: $newGameweek',
          );
          return;
        }
      } catch (e) {
        debugPrint('[INFO] FirebaseFantasyRankingsController: Internal API failed: $e');
      }

      // Ultimate fallback: safe default
      _currentGameweek.value = 7; // Safe fallback for current season
      _currentSeason.value = '2025/26'; // Updated to current season
      debugPrint(
        '[WARNING] FirebaseFantasyRankingsController: Using safe fallback gameweek: ${_currentGameweek.value}',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to load current gameweek - $e',
      );
      _currentGameweek.value = 1; // Fallback to week 1
    }
  }


  /// Set up weekly rankings listener (using unified points system)
  void _setupWeeklyRankingsListener() {
    final season = _currentSeason.value.replaceAll('/', '-');
    final gameweek = _currentGameweek.value;

    
    debugPrint('[INFO] FirebaseFantasyRankingsController: Setting up weekly rankings listener for gameweek $gameweek, season $season');
    
    // Try unified points system first (userPoints collection with gameweekBreakdown)
    if (_unifiedPointsService != null) {
      debugPrint('[INFO] FirebaseFantasyRankingsController: Using unified points system for gameweek rankings from userPoints collection');
      
      // Listen to userPoints collection and filter by gameweek
      _weeklyRankingsSubscription = _firestore
          .collection(FirestoreCollections.userPoints)
          .snapshots()
          .listen(
            (snapshot) => _onUnifiedWeeklyRankingsUpdate(snapshot, gameweek),
            onError: _onRankingsError,
          );
    } else {
      debugPrint('[INFO] FirebaseFantasyRankingsController: Using legacy gameweek rankings');
      
      // Fallback to legacy gameweek rankings
      _weeklyRankingsSubscription = _firestore
          .collection('gameweekStandings')
          .doc('${gameweek}_$season')
          .snapshots()
          .listen(
            _onWeeklyRankingsUpdate,
            onError: _onRankingsError,
          );
    }
  }

  /// Discover available gameweeks from Firebase data
  Future<void> discoverAvailableGameweeks() async {
    try {

      debugPrint('[INFO] FirebaseFantasyRankingsController: Discovering available gameweeks...');
      
      final snapshot = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .get();
      

      final availableGameweeks = <int>[];
      for (final doc in snapshot.docs) {
        final docId = doc.id;
        final gameweekStr = docId.split('_')[0];
        final gameweek = int.tryParse(gameweekStr);
        if (gameweek != null) {
          availableGameweeks.add(gameweek);
        }
      }

      availableGameweeks.sort();

      _availableGameweeks.assignAll(availableGameweeks);
      debugPrint('[INFO] FirebaseFantasyRankingsController: Available gameweeks: $availableGameweeks');
      

      // If we have available gameweeks, use the latest one
      if (availableGameweeks.isNotEmpty) {
        final latestGameweek = availableGameweeks.last;
        if (_currentGameweek.value != latestGameweek) {
          debugPrint(
            '[INFO] FirebaseFantasyRankingsController: Updating to latest available gameweek: $latestGameweek',
          );
          _currentGameweek.value = latestGameweek;
          _setupWeeklyRankingsListener(); // Restart listener with correct gameweek
        }
      } else {
        debugPrint(
          '[WARNING] FirebaseFantasyRankingsController: No gameweeks found in Firebase',
        );
      }
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to discover gameweeks: $e',
      );
    }
  }

  /// Set up seasonal rankings listener (using unified points system)
  void _setupSeasonalRankingsListener() {

    debugPrint('[INFO] FirebaseFantasyRankingsController: Setting up seasonal rankings listener');
    
    // Try unified points system first
    if (_unifiedPointsService != null) {
      debugPrint('[INFO] FirebaseFantasyRankingsController: Using unified points system for seasonal rankings');
      
      // Listen to unified points seasonal rankings
      _seasonalRankingsSubscription = _firestore
          .collection(FirestoreCollections.userPoints)
          .orderBy('totalPoints', descending: true)
          .snapshots()
          .listen(
            _onUnifiedSeasonalRankingsUpdate,
            onError: _onRankingsError,
          );
    } else {
      // Fallback to legacy seasonal rankings
      final season = _currentSeason.value.replaceAll('/', '-');
      debugPrint('[INFO] FirebaseFantasyRankingsController: Using legacy seasonal rankings for season: $season');
    

    _seasonalRankingsSubscription = _firestore
        .collection('seasonalRankings')
        .doc(season)
        .snapshots()

        .listen(
          _onSeasonalRankingsUpdate,
          onError: _onRankingsError,
        );
    }

  }


  /// Discover available seasonal data from Firebase
  Future<void> discoverAvailableSeasonalData() async {
    try {
      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: Discovering available seasonal data...',
      );

      final snapshot = await _firestore.collection('seasonalRankings').get();

      final availableSeasons = <String>[];
      for (final doc in snapshot.docs) {
        final docId = doc.id;
        availableSeasons.add(docId);
        debugPrint(
          '[INFO] FirebaseFantasyRankingsController: Found seasonal document: $docId',
        );
      }

      availableSeasons.sort();
      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: Available seasons: $availableSeasons',
      );

      // If current season doesn't exist but we have other seasons, use the latest one
      final currentSeason = _currentSeason.value.replaceAll('/', '-');
      if (!availableSeasons.contains(currentSeason) &&
          availableSeasons.isNotEmpty) {
        final latestSeason = availableSeasons.last;
        debugPrint(
          '[INFO] FirebaseFantasyRankingsController: Current season $currentSeason not found, using latest: $latestSeason',
        );
        _currentSeason.value = latestSeason.replaceAll('-', '/');
        _setupSeasonalRankingsListener(); // Restart listener with correct season
      }
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to discover seasonal data: $e',
      );
    }
  }

  /// Handle unified weekly rankings updates from userPoints collection with dynamic re-ranking
  void _onUnifiedWeeklyRankingsUpdate(QuerySnapshot snapshot, int gameweek) {
    try {
      // Set loading to false when we receive any response
      _isWeeklyLoading.value = false;
      
      debugPrint('[INFO] FirebaseFantasyRankingsController: Processing unified weekly rankings from userPoints collection for gameweek $gameweek with ${snapshot.docs.length} users');
      
      final List<FantasyRanking> rankings = [];
      final Map<String, FantasyRanking> userRankings = {};
      
      // First pass: collect all users with gameweek data
      final List<Map<String, dynamic>> gameweekUsers = [];
      
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final userId = doc.id;
        
        // Check if user has gameweek breakdown for this gameweek
        final gameweekBreakdown = data['gameweekBreakdown'] as Map<String, dynamic>?;
        if (gameweekBreakdown != null && gameweekBreakdown.containsKey(gameweek.toString())) {
          final gameweekData = gameweekBreakdown[gameweek.toString()] as Map<String, dynamic>;
          final points = gameweekData['points'] as int? ?? gameweekData['total'] as int? ?? 0;
          
          // Include all users with points data (even 0 points) for proper ranking
          gameweekUsers.add({
            'userId': userId,
            'displayName': data['displayName'] ?? 'Unknown User',
            'teamName': data['teamName'] ?? 'Unknown Team',
            'gameweekPoints': points,
            'totalPoints': data['totalPoints'] ?? 0,
            'gameweekData': gameweekData,
          });
        }
      }
      
      // Sort by gameweek points (descending) to calculate dynamic ranks
      gameweekUsers.sort((a, b) => (b['gameweekPoints'] as int).compareTo(a['gameweekPoints'] as int));
      
      // Second pass: create rankings with dynamic rank calculation
      for (int i = 0; i < gameweekUsers.length; i++) {
        final userData = gameweekUsers[i];
        final userId = userData['userId'] as String;
        final gameweekPoints = userData['gameweekPoints'] as int;
        final storedRank = (userData['gameweekData'] as Map<String, dynamic>)['rank'] as int? ?? 0;
        
        // Calculate dynamic rank (1-based)
        final dynamicRank = i + 1;
        
        // Use dynamic rank if it differs from stored rank, or if stored rank is 0
        final finalRank = (storedRank == 0 || storedRank != dynamicRank) ? dynamicRank : storedRank;
        
        final ranking = FantasyRanking(
          userId: userId,
          userDisplayName: userData['displayName'] as String,
          teamName: userData['teamName'] as String,
          rank: finalRank,
          totalPoints: userData['totalPoints'] as int,
          gameweekPoints: gameweekPoints,
          season: _currentSeason.value,
          gameweek: gameweek,
          lastUpdated: DateTime.now(),
          rankChanged: storedRank > 0 && storedRank != dynamicRank,
          pointsChanged: false, // Will be determined by _checkRankChanges
        );
        
        rankings.add(ranking);
        userRankings[userId] = ranking;
        
        // Log rank changes for debugging
        if (storedRank > 0 && storedRank != dynamicRank) {
          debugPrint('[RANKING] User ${userData['displayName']} rank changed from $storedRank to $dynamicRank (points: $gameweekPoints)');
        }
      }
      
      // Check for rank changes (this will detect both rank and points changes)
      _checkRankChanges(userRankings, 'weekly');
      
      // Update observables
      _weeklyRankings.assignAll(rankings);
      _updateUserRankings(userRankings);
      _lastUpdateTime.value = DateTime.now().toIso8601String();
      _totalUpdates.value++;
      _isConnected.value = true;
      
      debugPrint('[SUCCESS] FirebaseFantasyRankingsController: Dynamic weekly rankings updated with ${rankings.length} users for gameweek $gameweek (sorted by points)');
      
    } catch (e) {
      debugPrint('[ERROR] FirebaseFantasyRankingsController: Error processing unified weekly rankings: $e');
      _isConnected.value = false;
    }
  }

  /// Handle weekly rankings updates from Firebase (LEGACY)
  void _onWeeklyRankingsUpdate(DocumentSnapshot snapshot) {
    try {
      // Set loading to false when we receive any response
      _isWeeklyLoading.value = false;

      if (!snapshot.exists) {
        debugPrint(
          '[WARNING] Weekly rankings document does not exist for gameweek ${_currentGameweek.value}_${_currentSeason.value.replaceAll('/', '-')}',
        );
        _weeklyRankings.value = [];

        // Try to discover available gameweeks if current one doesn't exist
        discoverAvailableGameweeks();
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) {
        debugPrint('[WARNING] Weekly rankings document has no data');
        _weeklyRankings.value = [];
        return;
      }

      final rankingsList = data['standings'] as List<dynamic>?;
      if (rankingsList == null) {
        debugPrint('[WARNING] Weekly rankings document has no standings array');
        _weeklyRankings.value = [];
        return;
      }

      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: Received weekly rankings update with ${rankingsList.length} users',
      );

      final List<FantasyRanking> newRankings = [];
      final Map<String, FantasyRanking> newUserRankings = {};

      for (final rankingData in rankingsList) {
        final ranking = FantasyRanking.fromMap(
          rankingData as Map<String, dynamic>,
        );
        newRankings.add(ranking);
        newUserRankings[ranking.userId] = ranking;
      }

      // Check for rank changes
      _checkRankChanges(newUserRankings, 'weekly');

      // Update observables
      _weeklyRankings.value = newRankings;
      _updateUserRankings(newUserRankings);
      _lastUpdateTime.value = DateTime.now().toIso8601String();
      _totalUpdates.value++;
      _isConnected.value = true;

      debugPrint(
        '[SUCCESS] FirebaseFantasyRankingsController: Weekly rankings updated successfully',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to process weekly rankings update - $e',
      );
      _isConnected.value = false;
    }
  }

  /// Handle unified seasonal rankings updates from Firebase
  void _onUnifiedSeasonalRankingsUpdate(QuerySnapshot snapshot) {
    try {
      // Set loading to false when we receive any response
      _isSeasonalLoading.value = false;
      
      debugPrint('[INFO] FirebaseFantasyRankingsController: Processing unified seasonal rankings update with ${snapshot.docs.length} users');
      
      final List<FantasyRanking> rankings = [];
      final Map<String, FantasyRanking> userRankings = {};
      
      for (int i = 0; i < snapshot.docs.length; i++) {
        final doc = snapshot.docs[i];
        final data = doc.data() as Map<String, dynamic>;
        
        final ranking = FantasyRanking(
          userId: doc.id,
          userDisplayName: data['displayName'] ?? 'Unknown User',
          teamName: data['teamName'] ?? 'Unknown Team',
          rank: i + 1,
          totalPoints: data['totalPoints'] ?? 0,
          gameweekPoints: 0, // Not applicable for seasonal
          season: _currentSeason.value,
          gameweek: 0, // Not applicable for seasonal
          lastUpdated: DateTime.now(),
          rankChanged: false,
          pointsChanged: false,
        );
        
        rankings.add(ranking);
        userRankings[doc.id] = ranking;
      }
      
      _seasonalRankings.assignAll(rankings);
      _userRankings.assignAll(userRankings);
      
      _lastUpdateTime.value = DateTime.now().toIso8601String();
      _totalUpdates.value++;
      _isConnected.value = true;
      
      debugPrint('[SUCCESS] FirebaseFantasyRankingsController: Unified seasonal rankings updated with ${rankings.length} users');
      
    } catch (e) {
      debugPrint('[ERROR] FirebaseFantasyRankingsController: Error processing unified seasonal rankings: $e');
      _isConnected.value = false;
    }
  }

  /// Handle seasonal rankings updates from Firebase (LEGACY)
  void _onSeasonalRankingsUpdate(DocumentSnapshot snapshot) {
    try {
      // Set loading to false when we receive any response
      _isSeasonalLoading.value = false;

      if (!snapshot.exists) {
        debugPrint(
          '[WARNING] Seasonal rankings document does not exist for season ${_currentSeason.value.replaceAll('/', '-')}',
        );
        _seasonalRankings.value = [];

        // Try to discover available seasonal data if current season doesn't exist
        discoverAvailableSeasonalData();
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) {
        debugPrint('[WARNING] Seasonal rankings document has no data');
        _seasonalRankings.value = [];
        return;
      }

      final rankingsList = data['rankings'] as List<dynamic>?;
      if (rankingsList == null) {
        debugPrint(
          '[WARNING] Seasonal rankings document has no rankings array',
        );
        _seasonalRankings.value = [];
        return;
      }

      debugPrint(
        '[INFO] FirebaseFantasyRankingsController: Received seasonal rankings update with ${rankingsList.length} users',
      );

      final List<FantasyRanking> newRankings = [];
      final Map<String, FantasyRanking> newUserRankings = {};

      for (final rankingData in rankingsList) {
        final ranking = FantasyRanking.fromMap(
          rankingData as Map<String, dynamic>,
        );
        newRankings.add(ranking);
        newUserRankings[ranking.userId] = ranking;

        // Debug: Log seasonal points for first user to track the field mapping
        if (newRankings.length == 1) {
          debugPrint(
            '[DEBUG] First seasonal ranking - totalSeasonPoints: ${rankingData['totalSeasonPoints']}, totalPoints: ${rankingData['totalPoints']}, final totalPoints: ${ranking.totalPoints}',
          );
        }
      }

      // Check for rank changes
      _checkRankChanges(newUserRankings, 'seasonal');

      // Update observables
      _seasonalRankings.value = newRankings;
      _updateUserRankings(newUserRankings);
      _lastUpdateTime.value = DateTime.now().toIso8601String();
      _totalUpdates.value++;
      _isConnected.value = true;

      debugPrint(
        '[SUCCESS] FirebaseFantasyRankingsController: Seasonal rankings updated successfully',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseFantasyRankingsController: Failed to process seasonal rankings update - $e',
      );
      _isConnected.value = false;
    }
  }

  /// Update user rankings map incrementally
  void _updateUserRankings(Map<String, FantasyRanking> newRankings) {
    final Map<String, FantasyRanking> updatedRankings = Map.from(_userRankings);

    for (final entry in newRankings.entries) {
      updatedRankings[entry.key] = entry.value;
    }

    _userRankings.value = updatedRankings;
  }

  /// Handle rankings stream errors
  void _onRankingsError(dynamic error) {
    debugPrint(
      '[ERROR] FirebaseFantasyRankingsController: Stream error - $error',
    );
    _isConnected.value = false;
  }

  /// Check for rank changes and track them
  void _checkRankChanges(Map<String, FantasyRanking> newRankings, String type) {
    final Map<String, FantasyRanking> oldRankings = Map.from(_userRankings);

    for (final entry in newRankings.entries) {
      final userId = entry.key;
      final newRanking = entry.value;
      final oldRanking = oldRankings[userId];

      if (oldRanking != null && oldRanking.rank != newRanking.rank) {
        final change = RankChange(
          userId: userId,
          userDisplayName: newRanking.userDisplayName,
          oldRank: oldRanking.rank,
          newRank: newRanking.rank,
          timestamp: DateTime.now(),
          changeType: newRanking.rank < oldRanking.rank ? 'up' : 'down',
        );

        _recentChanges.add(change);

        // Keep only last 10 changes
        if (_recentChanges.length > 10) {
          _recentChanges.removeAt(0);
        }

        debugPrint(
          '[INFO] FirebaseFantasyRankingsController: User $userId moved from rank ${oldRanking.rank} to ${newRanking.rank} ($type)',
        );
      }
    }
  }

  /// Get ranking for specific user
  FantasyRanking? getUserRanking(String userId) {
    return _userRankings[userId];
  }

  /// Update current gameweek and season
  void updateCurrentGameweek(int gameweek) {
    if (_currentGameweek.value != gameweek) {
      _currentGameweek.value = gameweek;
      _setupWeeklyRankingsListener(); // Restart listener with new gameweek
    }
  }

  /// Update current season
  void updateCurrentSeason(String season) {
    if (_currentSeason.value != season) {
      _currentSeason.value = season;
      _setupWeeklyRankingsListener(); // Restart listeners with new season
      _setupSeasonalRankingsListener();
    }
  }

  /// Force refresh current gameweek
  Future<void> refreshCurrentGameweek() async {
    await loadCurrentGameweek();
    // Restart weekly rankings listener with new gameweek
    _setupWeeklyRankingsListener();
  }

  /// Force refresh seasonal data
  Future<void> refreshSeasonalData() async {
    await discoverAvailableSeasonalData();
    // Restart seasonal rankings listener with correct season
    _setupSeasonalRankingsListener();
  }

  /// Force re-rank weekly standings based on current points
  Future<void> rerankWeeklyStandings() async {
    try {
      debugPrint('[INFO] FirebaseFantasyRankingsController: Manually triggering weekly re-ranking...');
      
      // Force a fresh query to get latest data
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .get();
      
      // Process the snapshot to trigger re-ranking
      _onUnifiedWeeklyRankingsUpdate(snapshot, _currentGameweek.value);
      
      debugPrint('[SUCCESS] FirebaseFantasyRankingsController: Weekly re-ranking completed');
    } catch (e) {
      debugPrint('[ERROR] FirebaseFantasyRankingsController: Failed to re-rank weekly standings: $e');
    }
  }

  /// Get available gameweeks
  Future<List<int>> getAvailableGameweeks() async {
    try {

      final snapshot = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .get();
      

      final availableGameweeks = <int>[];
      for (final doc in snapshot.docs) {
        final docId = doc.id;
        final gameweekStr = docId.split('_')[0];
        final gameweek = int.tryParse(gameweekStr);
        if (gameweek != null) {
          availableGameweeks.add(gameweek);
        }
      }

      availableGameweeks.sort();
      return availableGameweeks;
    } catch (e) {
      debugPrint('[ERROR] Failed to get available gameweeks: $e');
      return [];
    }
  }

  /// Get available seasons
  Future<List<String>> getAvailableSeasons() async {
    try {
      final snapshot = await _firestore.collection('seasonalRankings').get();

      final availableSeasons = <String>[];
      for (final doc in snapshot.docs) {
        final docId = doc.id;
        availableSeasons.add(docId);
      }

      availableSeasons.sort();
      return availableSeasons;
    } catch (e) {
      debugPrint('[ERROR] Failed to get available seasons: $e');
      return [];
    }
  }

  /// Get available gameweeks
  List<int> get availableGameweeks => _availableGameweeks.toList();

  /// Get controller status
  Map<String, dynamic> getStatus() {
    return {
      'isInitialized': _isInitialized.value,
      'isConnected': _isConnected.value,
      'lastUpdateTime': _lastUpdateTime.value,
      'totalUpdates': _totalUpdates.value,
      'currentGameweek': _currentGameweek.value,
      'currentSeason': _currentSeason.value,
      'weeklyRankingsCount': _weeklyRankings.length,
      'seasonalRankingsCount': _seasonalRankings.length,
      'recentChangesCount': _recentChanges.length,
    };
  }
}
