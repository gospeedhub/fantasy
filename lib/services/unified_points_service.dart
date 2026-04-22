import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'dart:async'; // Import for StreamSubscription
import 'package:get_storage/get_storage.dart';
import '../models/unified_points_model.dart';
import '../constants/firestore_collections.dart';

/// Unified Points Service with Firestore-based data fetching
/// Data is loaded instantly via real-time listeners
class UnifiedPointsService extends GetxService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  UnifiedPointsService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final GetStorage _storage = GetStorage();

  // Observables
  final Rx<UnifiedUserPoints?> currentUserPoints = Rx<UnifiedUserPoints?>(null);
  final RxList<SeasonalRanking> seasonalRankings = <SeasonalRanking>[].obs;
  final RxList<GameweekRanking> gameweekRankings = <GameweekRanking>[].obs;
  final RxList<UnifiedPointsTransaction> userTransactions =
      <UnifiedPointsTransaction>[].obs;

  // State management
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;
  final RxInt currentGameweek = 0.obs;
  final RxInt maxResultsWeek = 0.obs;
  final RxString currentSeason = ''.obs;

  // Connection & Updates
  final RxBool isConnected = true.obs;
  final RxString lastUpdateTime = ''.obs;
  final RxInt totalUpdates = 0.obs;

  void _updateConnectionStatus() {
    isConnected.value = true;
    // simple time format
    final now = DateTime.now();
    lastUpdateTime.value =
        "${now.hour}:${now.minute.toString().padLeft(2, '0')}";
    totalUpdates.value++;
  }

  // Firestore streams
  StreamSubscription<DocumentSnapshot>? _userPointsStream;
  StreamSubscription<QuerySnapshot>? _seasonalRankingsStream;
  StreamSubscription<DocumentSnapshot>? _gameweekConfigStream;
  StreamSubscription<QuerySnapshot>?
  _transactionsStream; // ADDED: Transaction stream

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  void onInit() {
    super.onInit();
    debugPrint(
      '[INFO] UnifiedPointsService: Initializing with Firestore real-time listeners',
    );

    // Setup global listeners (Gameweek Config)
    _setupGameweekListener();

    // Restore from cache immediately to avoid flicker
    _restoreWeekFromCache();

    //  Fetch gameweek config directly on init to avoid "Week 1" delay
    fetchGameweekConfigDirectly();

    // Set up listeners based on auth state
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        debugPrint(
          '[INFO] UnifiedPointsService: User signed in, setting up Firestore listeners',
        );
        _setupRealtimeListeners(user.uid);
      } else {
        debugPrint(
          '[INFO] UnifiedPointsService: User signed out, clearing data and listeners',
        );
        _cleanupUserListeners();
        _clearAllData();
      }
    });
  }

  @override
  void onClose() {
    _cleanupUserListeners();
    _gameweekConfigStream?.cancel();
    _clearAllData();
    super.onClose();
  }

  /// Set up listener for system gameweek configuration
  void _setupGameweekListener() {
    try {
      _gameweekConfigStream = _firestore
          .collection('systemConfig')
          .doc('gameweekConfig')
          .snapshots()
          .listen(
            (snapshot) {
              if (snapshot.exists) {
                final data = snapshot.data();
                debugPrint('[DEBUG] Gameweek Listener: Doc data: $data');
                if (data != null) {
                  final newGameweek =
                      (data['currentGameweek'] as num?)?.toInt() ?? 1;
                  final newMaxResultsWeek =
                      (data['maxResultsWeek'] as num?)?.toInt() ?? 1;
                  final newSeason = data['season'] as String?;
                  if (newSeason != null && newSeason.isNotEmpty) {
                    currentSeason.value = newSeason;
                  }

                  debugPrint(
                    '[DEBUG] Gameweek Listener: Parsed GW: $newGameweek, MaxResults: $newMaxResultsWeek, Season: $newSeason',
                  );

                  // First, update the week and max results week (Resilient Loading)
                  if (currentGameweek.value != newGameweek ||
                      maxResultsWeek.value != newMaxResultsWeek) {
                    currentGameweek.value = newGameweek;
                    maxResultsWeek.value = newMaxResultsWeek;
                    
                    // Persist for next launch
                    _storage.write('cached_current_week_int', newGameweek);
                    _storage.write('cached_max_results_week', newMaxResultsWeek);
                    
                    debugPrint(
                      '[INFO] UnifiedPointsService: Week updated via stream - Gameweek: $newGameweek, MaxResults: $newMaxResultsWeek',
                    );

                    // If gameweek changed and is valid, reload gameweek rankings
                    if (currentGameweek.value > 0) {
                      loadGameweekRankings(currentGameweek.value);
                    }
                  }

                  // Second, update the season independently if present
                  if (newSeason != null &&
                      newSeason.isNotEmpty &&
                      currentSeason.value != newSeason) {
                    currentSeason.value = newSeason;
                    _storage.write('cached_current_season', newSeason);
                    debugPrint(
                      '[INFO] UnifiedPointsService: Season updated via stream - Season: $newSeason',
                    );
                  }
                }
              } else {
                debugPrint(
                  '[WARNING] Gameweek Listener: Snapshot does not exist',
                );
              }
            },
            onError: (error) {
              debugPrint(
                '[ERROR] UnifiedPointsService: Gameweek config stream error: $error',
              );
            },
          );
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to setup gameweek config stream: $e',
      );
    }
  }

  /// Directly fetch gameweek configuration from Firestore
  /// Used for initial sync and pull-to-refresh to avoid stream delays
  Future<void> fetchGameweekConfigDirectly() async {
    try {
      debugPrint(
        '[INFO] UnifiedPointsService: Fetching gameweek config directly...',
      );
      final docCount = await _firestore
          .collection('systemConfig')
          .doc('gameweekConfig')
          .get();

      if (docCount.exists && docCount.data() != null) {
        final data = docCount.data()!;
        final newGameweek = (data['currentGameweek'] as num?)?.toInt() ?? 1;
        final newMaxResultsWeek =
            (data['maxResultsWeek'] as num?)?.toInt() ?? 1;
        final newSeason = data['season'] as String?;
        // First, update the week and max results week (Resilient Loading)
        if (currentGameweek.value != newGameweek ||
            maxResultsWeek.value != newMaxResultsWeek) {
          currentGameweek.value = newGameweek;
          maxResultsWeek.value = newMaxResultsWeek;
          
          // Persist for next launch
          _storage.write('cached_current_week_int', newGameweek);
          
          debugPrint(
            '[SUCCESS] UnifiedPointsService: Week fetched directly - Gameweek: $newGameweek, MaxResults: $newMaxResultsWeek',
          );

          // Force reload rankings if week changed
          if (currentGameweek.value > 0) {
            loadGameweekRankings(currentGameweek.value);
          }
        }

        // Second, update the season independently if present
        if (newSeason != null &&
            newSeason.isNotEmpty &&
            currentSeason.value != newSeason) {
          currentSeason.value = newSeason;
          _storage.write('cached_current_season', newSeason);
          debugPrint(
            '[SUCCESS] UnifiedPointsService: Season fetched directly - Season: $newSeason',
          );
        }
      }
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to fetch gameweek config directly: $e',
      );
    }
  }

  /// Restore week configuration from local cache
  void _restoreWeekFromCache() {
    try {
      final cachedWeek = _storage.read('cached_current_week_int');
      final cachedMaxWeek = _storage.read('cached_max_results_week');
      final cachedSeason = _storage.read('cached_current_season');
      
      if (cachedWeek != null && cachedWeek is int && cachedWeek > 0) {
        currentGameweek.value = cachedWeek;
        debugPrint('[INFO] UnifiedPointsService: Restored week from cache: $cachedWeek');
      }

      if (cachedMaxWeek != null && cachedMaxWeek is int && cachedMaxWeek > 0) {
        maxResultsWeek.value = cachedMaxWeek;
        debugPrint('[INFO] UnifiedPointsService: Restored max results week from cache: $cachedMaxWeek');
      }
      
      if (cachedSeason != null && cachedSeason is String && cachedSeason.isNotEmpty) {
        currentSeason.value = cachedSeason;
        debugPrint('[INFO] UnifiedPointsService: Restored season from cache: $cachedSeason');
      }
    } catch (e) {
      debugPrint('[WARNING] UnifiedPointsService: Failed to restore week from cache: $e');
    }
  }

  /// Set up real-time listeners for user points and rankings
  void _setupRealtimeListeners(String userId) {
    _cleanupUserListeners(); // ensure no duplicates

    isLoading.value = true;

    // 1. Listen to User Points
    try {
      _userPointsStream = _firestore
          .collection(FirestoreCollections.userPoints)
          .doc(userId)
          .snapshots()
          .listen(
            (snapshot) {
              if (snapshot.exists) {
                try {
                  final data = snapshot.data();
                  if (data != null) {
                    // Ensure userId is present in data
                    data['userId'] = userId;
                    currentUserPoints.value = UnifiedUserPoints.fromMap(data);
                    debugPrint(
                      '[SUCCESS] UnifiedPointsService: User points updated via stream - Total: ${currentUserPoints.value?.totalPoints}',
                    );
                    _updateConnectionStatus();
                  }
                } catch (e) {
                  debugPrint(
                    '[ERROR] UnifiedPointsService: Error parsing user points stream: $e',
                  );
                  errorMessage.value = 'Error parsing points data';
                }
              } else {
                debugPrint(
                  '[INFO] UnifiedPointsService: No points document found for user',
                );
                currentUserPoints.value =
                    null; // Reset if doc deleted or not created yet
              }
              isLoading.value = false;
            },
            onError: (error) {
              debugPrint(
                '[ERROR] UnifiedPointsService: User points stream error: $error',
              );
              errorMessage.value = 'Failed to sync points: $error';
              isConnected.value = false;
              isLoading.value = false;
            },
          );
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to setup user points stream: $e',
      );
      isLoading.value = false;
    }

    // 2. Listen to Seasonal Rankings (Top 100)
    try {
      _seasonalRankingsStream = _firestore
          .collection(FirestoreCollections.seasonalRankings)
          .orderBy('rank')
          .limit(100) // Limit to top 100 for efficiency
          .snapshots()
          .listen(
            (snapshot) {
              final rankings = snapshot.docs.map((doc) {
                final data = doc.data();
                // Ensure ID is set
                data['userId'] = doc.id;
                return SeasonalRanking.fromMap(data);
              }).toList();

              seasonalRankings.assignAll(rankings);
              debugPrint(
                '[SUCCESS] UnifiedPointsService: Seasonal rankings updated via stream - Count: ${rankings.length}',
              );
              _updateConnectionStatus();
            },
            onError: (error) {
              debugPrint(
                '[ERROR] UnifiedPointsService: Seasonal rankings stream error: $error',
              );
              // Non-critical, just log
              isConnected.value = false;
            },
          );
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to setup seasonal rankings stream: $e',
      );
    }

    // 3. Listen to Points Transactions (Legacy collection for compatibility)
    try {
      debugPrint(
        '[INFO] UnifiedPointsService: Setting up transaction listener...',
      );
      // Query transactions (with orderBy for proper pagination/sorting)
      // This requires a composite index on [userId, createdAt]
      _transactionsStream = _firestore
          .collection(
            FirestoreCollections.userPointsTransactions,
          ) // Legacy collection
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .listen(
            (snapshot) {
              try {
                final transactions = snapshot.docs.map((doc) {
                  final data = doc.data();
                  data['id'] = doc.id;
                  return UnifiedPointsTransaction.fromMap(data);
                }).toList();

                userTransactions.assignAll(transactions);

                debugPrint(
                  '[INFO] UnifiedPointsService: Loaded ${userTransactions.length} legacy transactions',
                );
              } catch (e) {
                debugPrint(
                  '[ERROR] UnifiedPointsService: Error parsing legacy transactions: $e',
                );
              }
            },
            onError: (error) {
              // Only log error if it's NOT a "requires an index" error, to avoid spamming user
              if (error.toString().contains('failed-precondition')) {
                debugPrint(
                  '[WARNING] UnifiedPointsService: Transaction query requires index. Skipping for now.',
                );
              } else {
                debugPrint(
                  '[ERROR] UnifiedPointsService: Transaction stream error: $error',
                );
              }
            },
          );
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to setup transaction stream: $e',
      );
    }
  }

  /// Cleanup streams
  void _cleanupUserListeners() {
    _userPointsStream?.cancel();
    _seasonalRankingsStream?.cancel();
    _transactionsStream?.cancel(); // ADDED: Cancel transaction stream
    _userPointsStream = null;
    _seasonalRankingsStream = null;
    _transactionsStream = null;
  }

  /// Clear all data
  void clearData() {
    _cleanupUserListeners();
    _clearAllData();
  }

  /// Clear all data internally
  void _clearAllData() {
    currentUserPoints.value = null;
    seasonalRankings.clear();
    gameweekRankings.clear();
    userTransactions.clear();
  }

  /// Refresh all data manually (for pull-to-refresh)
  Future<void> refreshData() async {
    // For streams, "refresh" just means ensuring we are connected or fallback to API if needed.
    // We can also force a one-time fetch of gameweek rankings here since those might not be streamed to save bandwidth.

    final userId = currentUserId;
    if (userId == null) return;

    debugPrint('[INFO] UnifiedPointsService: Manual refresh requested');

    //  Fetch freshest gameweek config on pull-to-refresh
    await fetchGameweekConfigDirectly();

    // If streams are active, we might not need to do anything for points/seasonal.
    // But we can reload gameweek rankings if needed.
    if (currentGameweek.value > 0) {
      await loadGameweekRankings(currentGameweek.value);
    }

    // Check connection/stream health?
    if (_userPointsStream == null) {
      _setupRealtimeListeners(userId);
    }
  }

  /// Force refresh data by fetching directly from Firestore (bypassing stream cache)
  /// Key for resolving "Pending" states when streams might be stalled
  Future<void> forceRefreshData() async {
    final userId = currentUserId;
    if (userId == null) return;

    debugPrint(
      '[INFO] UnifiedPointsService: Forcing active data refresh from Firestore...',
    );

    // Don't set global isLoading to true to avoid UI flickering,
    // just fetch in background unless we really have no data
    if (currentUserPoints.value == null) {
      isLoading.value = true;
    }

    try {
      // 0. Fetch freshest gameweek config
      await fetchGameweekConfigDirectly();

      // 1. Fetch User Points directly
      final pointsDoc = await _firestore
          .collection(FirestoreCollections.userPoints)
          .doc(userId)
          .get();

      if (pointsDoc.exists && pointsDoc.data() != null) {
        final data = pointsDoc.data()!;
        data['userId'] = userId;
        final newPoints = UnifiedUserPoints.fromMap(data);

        // Update observable
        currentUserPoints.value = newPoints;

        debugPrint(
          '[SUCCESS] UnifiedPointsService: Forced refresh updated points - Rank: ${newPoints.rank}, Total: ${newPoints.totalPoints}',
        );
      } else {
        debugPrint(
          '[INFO] UnifiedPointsService: Forced refresh found no points doc',
        );
      }

      // 2. Reload Gameweek Rankings
      if (currentGameweek.value > 0) {
        await loadGameweekRankings(currentGameweek.value);
      }

      _updateConnectionStatus();
    } catch (e) {
      debugPrint('[ERROR] UnifiedPointsService: Forced refresh failed: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // --- API Fallbacks / Specific Loads ---

  /// Load gameweek rankings from Firestore
  Future<void> loadGameweekRankings(int gameweek, {String? season}) async {
    try {
      final targetSeason = season ?? currentSeason.value;
      // Format doc ID: "15_2025-26" (Week_Season)
      final seasonFormatted = targetSeason.replaceAll('/', '-');
      final docId = '${gameweek}_$seasonFormatted';

      debugPrint(
        '[INFO] UnifiedPointsService: Loading gameweek rankings from Firestore: $docId',
      );

      // Clear existing rankings to avoid showing stale data from previous weeks
      gameweekRankings.clear();

      final doc = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .doc(docId)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final rankingsList = data['rankings'] as List<dynamic>? ?? [];

        final List<GameweekRanking> rankings = [];
        for (final rankingData in rankingsList) {
          if (rankingData is Map<String, dynamic>) {
            rankings.add(GameweekRanking.fromMap(rankingData));
          }
        }

        gameweekRankings.assignAll(rankings);
        debugPrint(
          '[SUCCESS] UnifiedPointsService: Gameweek rankings loaded - ${rankings.length} users',
        );
      } else {
        debugPrint(
          '[WARNING] UnifiedPointsService: Gameweek rankings document not found: $docId',
        );
        gameweekRankings.clear();
      }
    } catch (e) {
      debugPrint(
        '[ERROR] UnifiedPointsService: Failed to load gameweek rankings: $e',
      );
      errorMessage.value = e.toString();
    }
  }

  // --- Helper Methods ---

  /// Get user's gameweek points for a specific gameweek
  Future<GameweekData?> getUserGameweekPoints(int gameweek) async {
    try {
      final userPoints = currentUserPoints.value;
      if (userPoints == null) return null;
      return userPoints.gameweekBreakdown[gameweek.toString()];
    } catch (e) {
      return null;
    }
  }

  /// Get user's current rank from seasonal rankings
  int? getCurrentUserRank() {
    return currentUserPoints.value?.rank;
  }

  /// Get user's current percentile from seasonal rankings
  double? getCurrentUserPercentile() {
    return currentUserPoints.value?.percentile;
  }

  /// Get user's gameweek rank for a specific gameweek
  int getGameweekRank(int gameweek) {
    final userPoints = currentUserPoints.value;

    // First trying getting rank from user's points doc
    if (userPoints != null) {
      final gameweekData = userPoints.gameweekBreakdown[gameweek.toString()];
      if (gameweekData != null && (gameweekData.rank ?? 0) > 0) {
        return gameweekData.rank!;
      }
    }

    // Fallback: Check if user exists in the loaded gameweek rankings
    // This handles cases where the individual user doc might not have the rank yet,
    // but the global leaderboard list does.
    if (gameweekRankings.isNotEmpty) {
      // Check if the loaded rankings are for the requested gameweek
      // Verify that the rankings in the list match the requested gameweek
      if (gameweekRankings.first.gameweek != gameweek) {
        debugPrint(
          '[WARNING] UnifiedPointsService: Cached rankings are for week ${gameweekRankings.first.gameweek}, but week $gameweek was requested. Skipping.',
        );
        return 0;
      }

      final userId = currentUserId;
      if (userId != null) {
        try {
          // Find user in the list
          final userRankEntry = gameweekRankings.firstWhereOrNull(
            (r) => r.userId == userId,
          );
          if (userRankEntry != null) {
            return userRankEntry.rank;
          }
        } catch (_) {
          // firstWhereOrNull is not available in standard dart:core without collection package
          // use standard try/catch with firstWhere
          try {
            final userRankEntry = gameweekRankings.firstWhere(
              (r) => r.userId == userId,
            );
            return userRankEntry.rank;
          } catch (_) {
            // User not found in rankings
          }
        }
      }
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
  PointsBreakdown get pointsBreakdown =>
      currentUserPoints.value?.breakdown ?? PointsBreakdown();
}
