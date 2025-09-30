import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'dart:async';
import '../constants/firestore_collections.dart';
import '../models/unified_points_model.dart';

/// Unified Points Service with Real-time Firebase Listeners
/// This service provides direct access to the unified points system with real-time updates
class UnifiedPointsService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Observable data with real-time updates
  final Rx<UnifiedUserPoints?> currentUserPoints = Rx<UnifiedUserPoints?>(null);
  final RxList<SeasonalRanking> seasonalRankings = <SeasonalRanking>[].obs;
  final RxList<GameweekRanking> gameweekRankings = <GameweekRanking>[].obs;
  final RxList<UnifiedPointsTransaction> userTransactions = <UnifiedPointsTransaction>[].obs;
  
  // State management
  final RxBool isLoading = false.obs;
  final RxBool isConnected = true.obs;
  final RxString errorMessage = ''.obs;
  final RxInt currentGameweek = 1.obs;
  final RxString currentSeason = '2025/26'.obs;

  // Stream subscriptions for real-time updates
  StreamSubscription<DocumentSnapshot>? _userPointsSubscription;
  StreamSubscription<QuerySnapshot>? _seasonalRankingsSubscription;
  StreamSubscription<DocumentSnapshot>? _gameweekRankingsSubscription;
  StreamSubscription<QuerySnapshot>? _transactionsSubscription;

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  void onInit() {
    super.onInit();
    debugPrint('[INFO] UnifiedPointsService: Initializing with real-time listeners...');
    
    // Initialize real-time listeners when user is authenticated
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        debugPrint('[INFO] UnifiedPointsService: User authenticated, setting up listeners');
        _setupRealTimeListeners();
      } else {
        debugPrint('[INFO] UnifiedPointsService: User signed out, cleaning up listeners');
        _cleanupListeners();
      }
    });
  }

  @override
  void onClose() {
    _cleanupListeners();
    super.onClose();
  }

  /// Set up all real-time listeners
  Future<void> _setupRealTimeListeners() async {
    final userId = currentUserId;
    if (userId == null) return;

    try {
      debugPrint('[INFO] UnifiedPointsService: Setting up real-time listeners for user: $userId');
      
      // Set up user points listener
      _setupUserPointsListener(userId);
      
      // Set up seasonal rankings listener
      _setupSeasonalRankingsListener();
      
      // Set up transactions listener
      _setupTransactionsListener(userId);
      
      // Load current gameweek and set up gameweek rankings listener
      await _loadCurrentGameweek();
      _setupGameweekRankingsListener();
      
      isConnected.value = true;
      debugPrint('[SUCCESS] UnifiedPointsService: All real-time listeners established');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to set up listeners: $e');
      errorMessage.value = e.toString();
      isConnected.value = false;
    }
  }

  /// Set up real-time listener for user's points
  void _setupUserPointsListener(String userId) {
    debugPrint('[INFO] UnifiedPointsService: Setting up user points listener for: $userId');
    
    _userPointsSubscription = _firestore
        .collection(FirestoreCollections.userPoints)
        .doc(userId)
        .snapshots()
        .listen(
          _onUserPointsUpdate,
          onError: _onListenerError,
        );
  }

  /// Set up real-time listener for seasonal rankings
  void _setupSeasonalRankingsListener() {
    debugPrint('[INFO] UnifiedPointsService: Setting up seasonal rankings listener');
    
    _seasonalRankingsSubscription = _firestore
        .collection(FirestoreCollections.userPoints)
        .orderBy('totalPoints', descending: true)
        .snapshots()
        .listen(
          _onSeasonalRankingsUpdate,
          onError: _onListenerError,
        );
  }

  /// Set up real-time listener for gameweek rankings
  void _setupGameweekRankingsListener() {
    final gameweek = currentGameweek.value;
    final season = currentSeason.value.replaceAll('/', '-');
    
    debugPrint('[INFO] UnifiedPointsService: Setting up gameweek rankings listener for gameweek $gameweek, season $season');
    
    _gameweekRankingsSubscription = _firestore
        .collection(FirestoreCollections.gameweekRankings)
        .doc('${gameweek}_$season')
        .snapshots()
        .listen(
          _onGameweekRankingsUpdate,
          onError: _onListenerError,
        );
  }

  /// Set up real-time listener for user transactions
  void _setupTransactionsListener(String userId) {
    debugPrint('[INFO] UnifiedPointsService: Setting up transactions listener for: $userId');
    
    _transactionsSubscription = _firestore
        .collection(FirestoreCollections.userPointsTransactions)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen(
          _onTransactionsUpdate,
          onError: _onListenerError,
        );
  }

  /// Handle user points updates
  void _onUserPointsUpdate(DocumentSnapshot snapshot) {
    try {
      if (!snapshot.exists) {
        debugPrint('[WARNING] UnifiedPointsService: User points document does not exist');
        currentUserPoints.value = null;
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) {
        debugPrint('[WARNING] UnifiedPointsService: User points document has no data');
        currentUserPoints.value = null;
        return;
      }

      debugPrint('[DEBUG] UnifiedPointsService: Processing user points data:');
      debugPrint('[DEBUG]   - Document ID: ${snapshot.id}');
      debugPrint('[DEBUG]   - Total Points: ${data['totalPoints']}');
      debugPrint('[DEBUG]   - Rank: ${data['rank']}');
      debugPrint('[DEBUG]   - Has gameweekBreakdown: ${data.containsKey('gameweekBreakdown')}');
      debugPrint('[DEBUG]   - Has pointsBreakdown: ${data.containsKey('pointsBreakdown')}');

      var userPoints = UnifiedUserPoints.fromMap(data);
      // Set the userId from the document ID if not present in data
      if (userPoints.userId.isEmpty) {
        userPoints = UnifiedUserPoints(
          userId: snapshot.id,
          totalPoints: userPoints.totalPoints,
          rank: userPoints.rank,
          percentile: userPoints.percentile,
          breakdown: userPoints.breakdown,
          gameweekBreakdown: userPoints.gameweekBreakdown,
          lastUpdated: userPoints.lastUpdated,
          rankingUpdatedAt: userPoints.rankingUpdatedAt,
          version: userPoints.version,
        );
      }
      currentUserPoints.value = userPoints;
      
      debugPrint('[INFO] UnifiedPointsService: User points updated - Total: ${userPoints.totalPoints}, Rank: ${userPoints.rank}');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Error processing user points update: $e');
      errorMessage.value = 'Failed to update user points: $e';
    }
  }

  /// Handle seasonal rankings updates
  void _onSeasonalRankingsUpdate(QuerySnapshot snapshot) {
    try {
      debugPrint('[INFO] UnifiedPointsService: Processing seasonal rankings update with ${snapshot.docs.length} users');
      
      final List<SeasonalRanking> rankings = [];
      
      for (int i = 0; i < snapshot.docs.length; i++) {
        final doc = snapshot.docs[i];
        final data = doc.data() as Map<String, dynamic>;
        
        // Get user display name and team name from other collections
        final ranking = SeasonalRanking(
          userId: doc.id,
          displayName: data['displayName'] ?? 'Unknown User',
          teamName: data['teamName'] ?? 'Unknown Team',
          totalPoints: data['totalPoints'] ?? 0,
          rank: i + 1, // Calculate rank based on position
          percentile: _calculatePercentile(i + 1, snapshot.docs.length),
          createdAt: DateTime.now(),
        );
        
        rankings.add(ranking);
      }
      
      seasonalRankings.assignAll(rankings);
      debugPrint('[SUCCESS] UnifiedPointsService: Seasonal rankings updated with ${rankings.length} users');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Error processing seasonal rankings: $e');
      errorMessage.value = 'Failed to update seasonal rankings: $e';
    }
  }

  /// Handle gameweek rankings updates
  void _onGameweekRankingsUpdate(DocumentSnapshot snapshot) {
    try {
      if (!snapshot.exists) {
        debugPrint('[WARNING] UnifiedPointsService: Gameweek rankings document does not exist');
        gameweekRankings.clear();
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) {
        debugPrint('[WARNING] UnifiedPointsService: Gameweek rankings document has no data');
        gameweekRankings.clear();
        return;
      }

      final rankingsList = data['rankings'] as List<dynamic>?;
      if (rankingsList == null) {
        debugPrint('[WARNING] UnifiedPointsService: Gameweek rankings document has no rankings array');
        gameweekRankings.clear();
        return;
      }

      debugPrint('[INFO] UnifiedPointsService: Processing gameweek rankings update with ${rankingsList.length} users');
      
      final List<GameweekRanking> rankings = [];
      for (final rankingData in rankingsList) {
        final ranking = GameweekRanking.fromMap(rankingData as Map<String, dynamic>);
        rankings.add(ranking);
      }
      
      gameweekRankings.assignAll(rankings);
      debugPrint('[SUCCESS] UnifiedPointsService: Gameweek rankings updated with ${rankings.length} users');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Error processing gameweek rankings: $e');
      errorMessage.value = 'Failed to update gameweek rankings: $e';
    }
  }

  /// Handle transactions updates
  void _onTransactionsUpdate(QuerySnapshot snapshot) {
    try {
      debugPrint('[INFO] UnifiedPointsService: Processing transactions update with ${snapshot.docs.length} transactions');
      
      final List<UnifiedPointsTransaction> transactions = [];
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final transaction = UnifiedPointsTransaction.fromMap(data);
        transactions.add(transaction);
      }
      
      userTransactions.assignAll(transactions);
      debugPrint('[SUCCESS] UnifiedPointsService: Transactions updated with ${transactions.length} entries');
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Error processing transactions: $e');
      errorMessage.value = 'Failed to update transactions: $e';
    }
  }

  /// Handle listener errors
  void _onListenerError(dynamic error) {
    debugPrint('[ERROR] UnifiedPointsService: Listener error: $error');
    errorMessage.value = 'Real-time update error: $error';
    isConnected.value = false;
  }

  /// Clean up all listeners
  void _cleanupListeners() {
    debugPrint('[INFO] UnifiedPointsService: Cleaning up all listeners');
    
    _userPointsSubscription?.cancel();
    _seasonalRankingsSubscription?.cancel();
    _gameweekRankingsSubscription?.cancel();
    _transactionsSubscription?.cancel();
    
    _userPointsSubscription = null;
    _seasonalRankingsSubscription = null;
    _gameweekRankingsSubscription = null;
    _transactionsSubscription = null;
    
    // Clear data
    currentUserPoints.value = null;
    seasonalRankings.clear();
    gameweekRankings.clear();
    userTransactions.clear();
  }

  /// Load current gameweek
  Future<void> _loadCurrentGameweek() async {
    try {
      // Try to get current gameweek from existing controller if available
      try {
        Get.find<dynamic>(); // This will be replaced with actual controller
        // Implementation depends on existing WeeklyPerformanceController
      } catch (e) {
        debugPrint('[INFO] UnifiedPointsService: No existing weekly controller found, using default gameweek');
      }
      
      // For now, use default values - this can be enhanced later
      currentGameweek.value = 5; // Default to gameweek 5
      currentSeason.value = '2025/26';
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to load current gameweek: $e');
      currentGameweek.value = 1;
      currentSeason.value = '2025/26';
    }
  }

  /// Calculate percentile
  double _calculatePercentile(int rank, int totalUsers) {
    if (totalUsers == 0) return 0.0;
    return ((totalUsers - rank + 1) / totalUsers) * 100;
  }

  /// Get user's gameweek points for a specific gameweek
  Future<GameweekData?> getUserGameweekPoints(int gameweek) async {
    try {
      final userId = currentUserId;
      if (userId == null) return null;

      final userPoints = currentUserPoints.value;
      if (userPoints == null) return null;

      final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
      return gameweekData;
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to get gameweek points: $e');
      return null;
    }
  }

  /// Refresh data manually (useful for pull-to-refresh)
  Future<void> refreshData() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final userId = currentUserId;
      if (userId != null) {
        // Re-setup listeners to get fresh data
        await _setupRealTimeListeners();
      }
      
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Failed to refresh data: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Get user's current rank from seasonal rankings
  int? getCurrentUserRank() {
    final userId = currentUserId;
    if (userId == null) return null;
    
    final userRanking = seasonalRankings.firstWhereOrNull(
      (ranking) => ranking.userId == userId,
    );
    
    return userRanking?.rank;
  }

  /// Get user's current percentile from seasonal rankings
  double? getCurrentUserPercentile() {
    final userId = currentUserId;
    if (userId == null) return null;
    
    final userRanking = seasonalRankings.firstWhereOrNull(
      (ranking) => ranking.userId == userId,
    );
    
    return userRanking?.percentile;
  }

  /// Get user's gameweek rank for a specific gameweek
  int getGameweekRank(int gameweek) {
    final userPoints = currentUserPoints.value;
    if (userPoints == null) return 0;
    
    // Check if gameweek rank is available in gameweekBreakdown
    final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
    if (gameweekData != null) {
      return gameweekData.rank ?? 0;
    }
    
    // Fallback: try to find in gameweek rankings
    final userId = currentUserId;
    if (userId != null) {
      final userRanking = gameweekRankings.firstWhereOrNull(
        (ranking) => ranking.userId == userId,
      );
      return userRanking?.rank ?? 0;
    }
    
    return 0;
  }

  /// Check if user has points data
  bool get hasUserPoints => currentUserPoints.value != null;

  /// Get total points for current user
  int get totalPoints => currentUserPoints.value?.totalPoints ?? 0;

  /// Get rank for current user
  int get rank => currentUserPoints.value?.rank ?? 0;

  /// Get percentile for current user
  double get percentile => currentUserPoints.value?.percentile ?? 0.0;

  /// Get points breakdown for current user
  PointsBreakdown get pointsBreakdown => currentUserPoints.value?.breakdown ?? PointsBreakdown();
}
