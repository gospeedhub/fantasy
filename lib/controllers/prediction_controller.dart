import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/prediction_model.dart';
import '../services/prediction_service.dart';
import '../services/usage_logging_service.dart';
import '../services/gameweek_firestore_service.dart';
import '../constants/firestore_collections.dart';

class PredictionController extends GetxController {
  // Retrieve PredictionService from dependency graph
  PredictionService get _predictionService => Get.find<PredictionService>();

  // Observable variables
  final RxBool _isWeeklyPredictionsLoading = false.obs;
  final RxBool _isSeasonWinnerLoading = false.obs;
  final RxBool _isMatchesLoading = false.obs;
  final RxBool _isStatsLoading = false.obs;
  final RxBool _isTeamsLoading = false.obs;
  final RxBool _isResultsLoading = false.obs;

  // Public getters for loading states
  bool get isWeeklyLoading => _isWeeklyPredictionsLoading.value;
  bool get isSeasonLoading => _isSeasonWinnerLoading.value;
  bool get isMatchesLoading => _isMatchesLoading.value;
  bool get isStatsLoading => _isStatsLoading.value;
  bool get isTeamsLoading => _isTeamsLoading.value;
  bool get isResultsLoading => _isResultsLoading.value;

  // Master state flag for global loading indicators
  final RxBool isLoading = false.obs;
  // UI state for initial data fetch
  final RxBool isInitialPredictionsLoad = true.obs;
  final RxBool hasBootstrappedPredictions = false.obs;
  final RxString predictionBootstrapError = ''.obs;

  // Helper to update master loading flag based on granular ones
  void _updateMasterLoadingState() {
    isLoading.value =
        _isWeeklyPredictionsLoading.value ||
        _isSeasonWinnerLoading.value ||
        _isMatchesLoading.value ||
        _isStatsLoading.value ||
        _isTeamsLoading.value ||
        _isResultsLoading.value;
  }

  final RxBool isCreatingPrediction = false.obs;
  final RxList<Map<String, dynamic>> teams = <Map<String, dynamic>>[].obs;

  // Reactive state variables
  final RxList<Map<String, dynamic>> fixturesWithStatus =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> liveMatches = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> matchResults =
      <Map<String, dynamic>>[].obs;
  final RxBool isLiveMode = false.obs;
  final RxString selectedGameweek = ''.obs;
  final RxInt selectedResultsWeek = 1.obs;
  // Proxy maxResultsWeek from GameweekFirestoreService for UI binding
  RxInt get maxResultsWeekRx =>
      Get.find<GameweekFirestoreService>().maxResultsWeekRx;

  // Timer for live updates
  Timer? _liveUpdateTimer;

  // Season Winner Predictions
  final Rx<SeasonWinnerPrediction?> currentSeasonPrediction =
      Rx<SeasonWinnerPrediction?>(null);
  final RxList<SeasonWinnerPrediction> seasonPredictions =
      <SeasonWinnerPrediction>[].obs;

  // Weekly Match Predictions
  final RxList<WeeklyMatchPrediction> weeklyPredictions =
      <WeeklyMatchPrediction>[].obs;
  final RxList<Map<String, dynamic>> upcomingMatches =
      <Map<String, dynamic>>[].obs;

  // --- New reactive countdown state ---
  final RxMap<String, Duration> countdowns = <String, Duration>{}.obs;
  // Observable for matches specifically within the 24h prediction window
  final RxList<Map<String, dynamic>> filteredMatchesForPrediction =
      <Map<String, dynamic>>[].obs;
  final Duration _lockDelta = const Duration(minutes: 5);

  Timer? _ticker;
  Worker? _upcomingWatcher;
  StreamSubscription? _statusSubscription;
  DateTime? _lastFixturesUpdate;
  bool _lastWindowState = false;
  Timer? _pulseTimer;

  // Prediction Stats
  final Rx<PredictionStats?> predictionStats = Rx<PredictionStats?>(null);
  final RxList<PredictionStats> predictionLeaderboard = <PredictionStats>[].obs;

  // Prediction Settings
  final RxString predictionStatus =
      'auto_24h'.obs; // 'auto_24h', 'scheduled', 'forced_open', 'forced_closed'
  final RxBool isAuthWindowOpen = false.obs; // Authoritative server decision
  final Rxn<DateTime> predictionOpeningTime = Rxn<DateTime>();
  final Rxn<DateTime> predictionClosingTime = Rxn<DateTime>();
  final RxString administrativeReason = ''.obs;
  bool _hasInitializedResultsRange = false;

  // Error handling
  final RxString errorMessage = ''.obs;
  bool get hasCachedPredictionData =>
      upcomingMatches.isNotEmpty ||
      filteredMatchesForPrediction.isNotEmpty ||
      weeklyPredictions.isNotEmpty ||
      currentSeasonPrediction.value != null;
  bool get showBootstrapSkeleton =>
      isInitialPredictionsLoad.value &&
      !hasBootstrappedPredictions.value &&
      !hasCachedPredictionData;
  bool get showPredictionBootstrapError =>
      hasBootstrappedPredictions.value &&
      !hasCachedPredictionData &&
      predictionBootstrapError.value.isNotEmpty;
  bool get isPredictionBackgroundRefreshing =>
      _isWeeklyPredictionsLoading.value ||
      _isSeasonWinnerLoading.value ||
      _isMatchesLoading.value ||
      _isStatsLoading.value ||
      _isTeamsLoading.value;

  @override
  void onInit() {
    super.onInit();
    clearError();
    // Periodic polling disabled
    // Live matches updated via:
    // 1. Manual fetch (pull-to-refresh)
    // 2. Navigation to live matches screen
    // 3. User updateLiveMatches() call

    // --- Countdown setup ---
    // recompute once on start
    _recomputeCountdowns();

    // Fetch initial settings
    getPredictionSettings(silent: true);

    // Reactive Sync: Ensure Results section defaults to the latest week with data
    // This worker eliminates the race condition between controller init and Firestore data arrival
    ever<int>(maxResultsWeekRx, (maxGW) {
      if (!_hasInitializedResultsRange && maxGW > 0) {
        debugPrint(
          '[SYNC] PredictionController: Auto-initializing results to week $maxGW',
        );
        selectedResultsWeek.value = maxGW;
        updateMatchResults(maxGW);
        _hasInitializedResultsRange = true;
      }
    });

    // Ticker for local countdown updates
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _recomputeCountdowns(),
    );

    // Recompute whenever upcomingMatches changes (fetch completes, etc.)
    _upcomingWatcher = ever<List<Map<String, dynamic>>>(upcomingMatches, (_) {
      // Requirement: Update filters FIRST so countdowns see the most current match states
      updateFilteredMatches();
      _recomputeCountdowns();
    });

    // Initialize real-time status sync
    _initStatusListener();
  }

  @override
  void onClose() {
    _liveUpdateTimer?.cancel();
    _ticker?.cancel();
    _upcomingWatcher?.dispose();
    _statusSubscription?.cancel();
    _pulseTimer?.cancel();
    super.onClose();
  }

  void clearError() {
    errorMessage.value = '';
  }

  /// Initializes real-time listener for administrative status updates
  void _initStatusListener() {
    try {
      _statusSubscription = FirebaseFirestore.instance
          .collection(FirestoreCollections.systemConfig)
          .doc('predictions')
          .snapshots()
          .listen(
            (snapshot) {
              if (snapshot.exists) {
                final data = snapshot.data();
                if (data != null) {
                  // 1. BROADCAST REFRESH: Check if matches need re-fetching from pulse
                  final Timestamp? fixturesUpdate =
                      data['fixturesUpdatedAt'] as Timestamp?;
                  if (fixturesUpdate != null) {
                    final DateTime newUpdate = fixturesUpdate.toDate();
                    if (_lastFixturesUpdate == null) {
                      // Initial connection: just sync the timestamp
                      _lastFixturesUpdate = newUpdate;
                    } else if (newUpdate.isAfter(_lastFixturesUpdate!)) {
                      // Pulse received: Admin status update
                      _lastFixturesUpdate = newUpdate;

                      // Debounce: Cancel previous timer if it exists
                      _pulseTimer?.cancel();

                      debugPrint(
                        '[REALTIME] Fixture pulse received: Scheduling refresh in 2s...',
                      );

                      // Delay for document propagation and debouncing
                      _pulseTimer = Timer(const Duration(seconds: 2), () {
                        if (!isLoading.value) {
                          loadAllPredictionData(
                            forceRefresh: true,
                            silent: true,
                          );
                        }
                      });
                    }
                  }

                  // 2. Global status no longer dictates total system availability
                  // We still sync these for optional UI display, but they don't block the screen
                  String rawStatus = data['status'] ?? 'auto_24h';
                  if (rawStatus == 'auto') rawStatus = 'auto_24h';
                  if (rawStatus == 'open') rawStatus = 'forced_open';
                  if (rawStatus == 'closed') rawStatus = 'forced_closed';
                  predictionStatus.value = rawStatus;
                  administrativeReason.value = (data['reason'] ?? '')
                      .toString();

                  // 3. Update Window state MUST always be derived from available matches
                  // this ensures that if even ONE match is open, the prediction screen is accessible
                  isAuthWindowOpen.value =
                      filteredMatchesForPrediction.isNotEmpty;

                  // 4. Update UI components
                  _recomputeCountdowns();
                  updateFilteredMatches();
                  debugPrint(
                    '[REALTIME] PredictionController: Listener synced state pulse (Status: $rawStatus)',
                  );
                }
              }
            },
            onError: (e) {
              debugPrint(
                '[ERROR] PredictionController: Status listener failed: $e',
              );
            },
          );
    } catch (e) {
      debugPrint('[ERROR] PredictionController: Error setting up listener: $e');
    }
  }

  // --- Countdown Methods ---

  // Computes time until lock for a match
  Duration timeUntilLock(Map<String, dynamic> match) {
    try {
      final kickoff = DateTime.parse(match['kickoff'].toString()).toLocal();
      final lockAt = kickoff.subtract(_lockDelta);
      final now = DateTime.now();
      final left = lockAt.difference(now);
      if (left.isNegative) return Duration.zero;
      return left;
    } catch (_) {
      // Return default duration if parsing fails
      return const Duration(hours: 9999);
    }
  }

  bool isPredictionLocked(Map<String, dynamic> match) {
    return timeUntilLock(match) == Duration.zero;
  }

  /// Get the first upcoming match (earliest kickoff)
  /// Returns null if no matches available
  Map<String, dynamic>? getFirstUpcomingMatch() {
    if (upcomingMatches.isEmpty) return null;

    try {
      final sortedMatches = List<Map<String, dynamic>>.from(upcomingMatches);
      sortedMatches.sort((a, b) {
        try {
          final aKickoff = DateTime.parse(
            a['kickoff']?.toString() ?? a['date']?.toString() ?? '',
          );
          final bKickoff = DateTime.parse(
            b['kickoff']?.toString() ?? b['date']?.toString() ?? '',
          );
          return aKickoff.compareTo(bKickoff);
        } catch (_) {
          return 0;
        }
      });

      return sortedMatches.isNotEmpty ? sortedMatches.first : null;
    } catch (e) {
      print('[ERROR] PredictionController: Error getting first match: $e');
      return null;
    }
  }

  /// Get the kickoff DateTime of the first upcoming match
  /// Returns null if no matches available
  DateTime? getFirstMatchKickoff() {
    final firstMatch = getFirstUpcomingMatch();
    if (firstMatch == null) return null;

    try {
      final kickoffStr =
          firstMatch['kickoff']?.toString() ?? firstMatch['date']?.toString();
      if (kickoffStr == null) return null;
      return DateTime.parse(kickoffStr).toLocal();
    } catch (e) {
      print('[ERROR] PredictionController: Error parsing kickoff: $e');
      return null;
    }
  }

  /// Get the duration until the prediction window opens (24 hours before first match kickoff)
  /// Returns null if no matches available or calculation fails
  Duration? getTimeUntilPredictionWindowOpens() {
    final kickoff = getFirstMatchKickoff();
    if (kickoff == null) return null;

    try {
      final now = DateTime.now();
      final Map<String, dynamic>? firstMatch = getFirstUpcomingMatch();
      final String status = firstMatch?['predictionStatus'] ?? 'auto_24h';

      if (status == 'scheduled') {
        final openTime = parseAdminDateTime(
          firstMatch?['predictionOpeningTime'],
        );
        if (openTime == null || openTime.isBefore(now)) return Duration.zero;
        return openTime.difference(now);
      } else if (status == 'forced_open' || status == 'forced_closed') {
        return Duration.zero;
      }

      // Default: auto_24h (24 hours before kickoff)
      final predictionOpenTime = kickoff.subtract(const Duration(hours: 24));
      final duration = predictionOpenTime.difference(now);
      return duration.isNegative ? Duration.zero : duration;
    } catch (e) {
      print(
        '[ERROR] PredictionController: Error calculating time until window opens: $e',
      );
      return null;
    }
  }

  /// Format countdown duration as a human-readable string
  /// Includes days, hours, minutes, and seconds
  String formatCountdown(Duration duration) {
    if (duration.isNegative) return '0s';

    final days = duration.inDays;
    final hours = duration.inHours.remainder(24);
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (days > 0) {
      return days == 1
          ? '1 day${hours > 0 ? ' ${hours}h' : ''}${minutes > 0 ? ' ${minutes}m' : ''}${seconds > 0 ? ' ${seconds}s' : ''}'
          : '$days days${hours > 0 ? ' ${hours}h' : ''}${minutes > 0 ? ' ${minutes}m' : ''}${seconds > 0 ? ' ${seconds}s' : ''}';
    } else if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }

  /// Check if there are matches currently open for prediction
  bool isPredictionWindowOpen() {
    return filteredMatchesForPrediction.isNotEmpty;
  }

  bool isWithinAutoPredictionWindow() {
    final kickoff = getFirstMatchKickoff();
    if (kickoff == null) return false;

    final now = DateTime.now();
    final timeUntilKickoff = kickoff.difference(now);

    // Window opens 24 hours before kickoff
    return !timeUntilKickoff.isNegative && timeUntilKickoff.inHours <= 24;
  }

  bool isWithinScheduledWindow() {
    final now = DateTime.now();
    if (predictionOpeningTime.value == null ||
        predictionClosingTime.value == null) {
      return false;
    }
    return now.isAfter(predictionOpeningTime.value!) &&
        now.isBefore(predictionClosingTime.value!);
  }

  bool _isTickerRefreshing = false;

  // Recompute countdowns for all upcoming matches
  void _recomputeCountdowns() {
    // 1. Guard against "Flapping" while a fetch is already in progress
    // Requirement: Do not trigger if already refreshing OR during initial bootstrap
    if (_isTickerRefreshing ||
        isLoading.value ||
        isInitialPredictionsLoad.value)
      return;

    final bool currentWindowState = isPredictionWindowOpen();

    // 2. Detect state transition (Closed -> Open) to trigger automatic re-fetch
    if (currentWindowState && !_lastWindowState) {
      print(
        '[TICKER] Prediction window just opened! Triggering automatic match refresh...',
      );

      // Update state immediately to prevent re-triggering
      _lastWindowState = true;
      _isTickerRefreshing = true;

      // Use silent refresh and clear flag when done
      loadAllPredictionData(forceRefresh: true, silent: true)
          .then((_) {
            _isTickerRefreshing = false;
          })
          .catchError((_) {
            _isTickerRefreshing = false;
          });
      return;
    }

    // Always update the anchor state when NOT loading to ensure transition detection
    _lastWindowState = currentWindowState;

    // 3. Update countdown maps for all matches
    final list = upcomingMatches; // RxList<Map<String,dynamic>>
    for (final m in list) {
      countdowns[m['matchId'].toString()] = timeUntilLock(m);
    }

    // 3. Ensure UI filters are updated relative to current time
    updateFilteredMatches();
  }

  // Additional Methods

  /// Get Premier League teams
  Future<void> getPremierLeagueTeams({bool silent = false}) async {
    try {
      if (!silent) {
        debugPrint(
          '[REFRESHING] PredictionController: Starting to load Premier League teams...',
        );
        _isTeamsLoading.value = true;
        _updateMasterLoadingState();
      }

      // Set operation timeout
      final teamsData = await _predictionService
          .getPremierLeagueTeams()
          .timeout(const Duration(seconds: 30));

      debugPrint(
        '[SUCCESS] PredictionController: Loaded ${teamsData.length} teams',
      );
      teams.assignAll(
        teamsData.map(
          (team) => {
            'id': team.id,
            'name': team.name,
            'logo': team.logoUrl,
            'shortName': team.shortName,
          },
        ),
      );
    } catch (e) {
      debugPrint(
        '[ERROR] PredictionController: Error getting Premier League teams: $e',
      );
      teams.clear();
    } finally {
      _isTeamsLoading.value = false;
      _updateMasterLoadingState();
      if (!silent) {
        debugPrint(
          '[REFRESHING] PredictionController: Teams loading completed',
        );
      }
    }
  }

  /// Get fixtures with prediction status
  Future<void> getFixturesWithPredictionStatus(
    String leagueId, {
    String? gameweek,
  }) async {
    try {
      _isMatchesLoading.value = true;
      _updateMasterLoadingState();
      clearError();

      final fixtures = await _predictionService.getFixturesWithPredictionStatus(
        leagueId,
        gameweek: gameweek,
      );
      fixturesWithStatus.assignAll(fixtures);

      // Check if any matches are live
      final liveMatches = fixtures.where((f) => f['status'] == 'live').toList();
      isLiveMode.value = liveMatches.isNotEmpty;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      _isMatchesLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Update live matches
  Future<void> updateLiveMatches({bool silent = false}) async {
    try {
      if (!silent) {
        _isMatchesLoading.value = true;
        _updateMasterLoadingState();
      }
      final liveMatches = await _predictionService.getLiveMatchUpdates();
      this.liveMatches.assignAll(liveMatches);
    } catch (e) {
      print('Error updating live matches: $e');
    } finally {
      _isMatchesLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Update match results for a specific week
  Future<void> updateMatchResults(int week, {bool silent = false}) async {
    try {
      _isResultsLoading.value = true;
      // If silent is true, we don't trigger the master loading state (keeps UI interactive)
      if (!silent) _updateMasterLoadingState();

      selectedResultsWeek.value = week;

      // Silently refresh live matches whenever results week is changed
      updateLiveMatches(silent: true);

      final results = await _predictionService.getMatchResults(week);
      matchResults.assignAll(results);
    } catch (e) {
      print('Error updating match results: $e');
    } finally {
      _isResultsLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Get current gameweek
  Future<int> getCurrentGameweek() async {
    try {
      return await _predictionService.getCurrentGameweek();
    } catch (e) {
      print('Error getting current gameweek: $e');
      return 1; // Default to gameweek 1
    }
  }

  /// Get next gameweek
  Future<int> getNextGameweek() async {
    try {
      return await _predictionService.getNextGameweek();
    } catch (e) {
      print('Error getting next gameweek: $e');
      return 2; // Default to gameweek 2
    }
  }

  /// Get maximum gameweek with results
  Future<int> getMaxResultsWeek() async {
    try {
      return await _predictionService.getMaxResultsWeek();
    } catch (e) {
      print('Error getting max results week: $e');
      return await getCurrentGameweek();
    }
  }

  // Season Winner Prediction Methods

  /// Create a season winner prediction
  Future<bool> createSeasonWinnerPrediction({
    required String predictedTeamId,
    required String predictedTeamName,
    int? predictedGoals,
    String? topScorer,
  }) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      final prediction = await _predictionService.createSeasonWinnerPrediction(
        teamId: predictedTeamId,
        teamName: predictedTeamName,
        predictedGoals: predictedGoals,
        topScorer: topScorer,
      );

      currentSeasonPrediction.value = prediction;

      // Update the list if it exists
      final existingIndex = seasonPredictions.indexWhere(
        (p) => p.id == prediction.id,
      );
      if (existingIndex >= 0) {
        seasonPredictions[existingIndex] = prediction;
      } else {
        seasonPredictions.add(prediction);
      }

      // Log to usage logs for admin panel
      try {
        final usageLogging = Get.find<UsageLoggingService>();
        await usageLogging.logAction(
          'season_prediction_create',
          screen: 'season_winner_prediction',
          metadata: {
            'teamId': predictedTeamId,
            'teamName': predictedTeamName,
            'predictedGoals': predictedGoals,
            'topScorer': topScorer,
          },
        );
      } catch (e) {
        print('[WARNING] Failed to log season prediction to usage logs: $e');
      }

      return true;
    } catch (e) {
      final error = e.toString();
      errorMessage.value = _standardizeErrorMessage(e);

      // Refresh prediction settings upon specific error conditions
      if (error.contains('closed') ||
          error.contains('administration') ||
          error.contains('forced_closed')) {
        print(
          '🔮 PredictionController: Refreshing status due to closed window error: $error',
        );
        await getPredictionSettings(silent: true);
      }
      return false;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Get user's season winner prediction for a league
  Future<void> getSeasonWinnerPrediction({bool silent = false}) async {
    try {
      if (!silent) {
        _isSeasonWinnerLoading.value = true;
        _updateMasterLoadingState();
      }
      clearError();

      print('🔮 PredictionController: Getting season winner prediction');

      final prediction = await _predictionService.getSeasonWinnerPrediction();
      print(
        '🔮 PredictionController: Retrieved season winner prediction: ${prediction != null ? 'exists' : 'null'}',
      );

      currentSeasonPrediction.value = prediction;
    } catch (e) {
      print(
        '[ERROR] PredictionController: Error getting season winner prediction: $e',
      );
      errorMessage.value = _standardizeErrorMessage(e);
    } finally {
      _isSeasonWinnerLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Get all season winner predictions for a league
  Future<void> getSeasonWinnerPredictionsByLeague(String leagueId) async {
    try {
      _isSeasonWinnerLoading.value = true;
      _updateMasterLoadingState();
      clearError();

      final predictions = await _predictionService
          .getSeasonWinnerPredictionsByLeague(leagueId);
      seasonPredictions.assignAll(predictions);
    } catch (e) {
      errorMessage.value = _standardizeErrorMessage(e);
    } finally {
      _isSeasonWinnerLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  // Weekly Match Prediction Methods

  Future<bool> createWeeklyMatchPrediction({
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required DateTime matchKickoff,
  }) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      final prediction = await _predictionService.createWeeklyMatchPrediction(
        matchId: matchId,
        homeTeamId: homeTeamId,
        homeTeamName: homeTeamName,
        awayTeamId: awayTeamId,
        awayTeamName: awayTeamName,
        predictedResult: predictedResult,
        predictedHomeScore: predictedHomeScore,
        predictedAwayScore: predictedAwayScore,
        matchKickoff: matchKickoff,
      );

      // Update the list
      final existingIndex = weeklyPredictions.indexWhere(
        (p) => p.id == prediction.id,
      );
      if (existingIndex >= 0) {
        weeklyPredictions[existingIndex] = prediction;
      } else {
        weeklyPredictions.add(prediction);
      }

      // Log to usage logs for admin panel
      try {
        final usageLogging = Get.find<UsageLoggingService>();
        await usageLogging.logAction(
          'weekly_prediction_create',
          screen: 'weekly_match_prediction',
          metadata: {
            'matchId': matchId,
            'homeTeam': homeTeamName,
            'awayTeam': awayTeamName,
            'predictedResult': predictedResult,
            'hasScore':
                predictedHomeScore != null && predictedAwayScore != null,
          },
        );
      } catch (e) {
        print('[WARNING] Failed to log weekly prediction to usage logs: $e');
      }

      return true;
    } catch (e) {
      final error = e.toString();
      errorMessage.value = _standardizeErrorMessage(e);

      // Refresh prediction settings upon specific error conditions
      if (error.contains('closed') ||
          error.contains('administration') ||
          error.contains('forced_closed') ||
          error.contains('window') ||
          error.contains('kickoff') ||
          error.contains('unavailable')) {
        await getPredictionSettings(silent: true);
      }
      return false;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Create bulk weekly match predictions
  Future<Map<String, dynamic>?> createBulkPredictions(
    List<Map<String, dynamic>> predictions,
  ) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      print(
        '🔮 PredictionController: Creating ${predictions.length} bulk predictions',
      );

      final result = await _predictionService.createBulkWeeklyPredictions(
        predictions: predictions,
      );

      // Refresh user predictions list after bulk submission
      await getWeeklyMatchPredictionsByLeague(silent: true);

      // Log to usage logs
      try {
        final usageLogging = Get.find<UsageLoggingService>();
        await usageLogging.logAction(
          'batch_weekly_prediction_create',
          screen: 'weekly_match_prediction',
          metadata: {
            'count': predictions.length,
            'successCount': result['successCount'],
            'failedCount': result['failedCount'],
          },
        );
      } catch (e) {
        print('[WARNING] Failed to log bulk prediction to usage logs: $e');
      }

      return result;
    } catch (e) {
      final error = e.toString();
      print(
        '[ERROR] PredictionController: Error creating bulk predictions: $error',
      );
      errorMessage.value = _standardizeErrorMessage(e);

      if (error.contains('closed') ||
          error.contains('window') ||
          error.contains('kickoff')) {
        await getPredictionSettings(silent: true);
      }
      return null;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Get user's weekly match prediction for a specific match
  Future<WeeklyMatchPrediction?> getWeeklyMatchPrediction(
    String matchId,
  ) async {
    try {
      clearError();

      final prediction = await _predictionService.getWeeklyMatchPrediction(
        matchId,
      );

      // Update the list if prediction exists
      if (prediction != null) {
        final existingIndex = weeklyPredictions.indexWhere(
          (p) => p.id == prediction.id,
        );
        if (existingIndex >= 0) {
          weeklyPredictions[existingIndex] = prediction;
        } else {
          weeklyPredictions.add(prediction);
        }
      }

      return prediction;
    } catch (e) {
      errorMessage.value = e.toString();
      return null;
    }
  }

  /// Get all weekly match predictions for a league
  Future<void> getWeeklyMatchPredictionsByLeague({bool silent = false}) async {
    try {
      if (!silent) {
        _isWeeklyPredictionsLoading.value = true;
        _updateMasterLoadingState();
      }
      clearError();

      print('🔮 PredictionController: Getting weekly predictions');

      final predictions = await _predictionService
          .getLeagueWeeklyMatchPredictions();
      print(
        '🔮 PredictionController: Retrieved ${predictions.length} weekly predictions',
      );

      weeklyPredictions.assignAll(predictions);
    } catch (e) {
      print(
        '[ERROR] PredictionController: Error getting weekly predictions: $e',
      );
      errorMessage.value = e.toString();
    } finally {
      _isWeeklyPredictionsLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Get upcoming matches for prediction
  /// Centralized method to fetch upcoming matches and update state
  Future<void> getUpcomingMatchesForPrediction({
    int limit = 10,
    bool forceRefresh = false,
    bool filterWithin24Hours = false,
    bool silent = false,
  }) async {
    // If already loading matches specifically, return unless forced
    if (_isMatchesLoading.value && !forceRefresh && !silent) return;

    try {
      if (!silent) {
        _isMatchesLoading.value = true;
        _updateMasterLoadingState();
      }
      clearError();

      print(
        '🔮 PredictionController: Centralized fetching upcoming matches...',
      );

      // Fetch comprehensive list of upcoming matches
      final matches = await _predictionService.getUpcomingMatchesForPrediction(
        filterWithin24Hours: false,
      );

      print(
        '🔮 PredictionController: Retrieved ${matches.length} total upcoming matches',
      );

      // Update the main list
      upcomingMatches.assignAll(matches);

      // Update the filtered list for the predictions screen (within 24h)
      updateFilteredMatches();

      _recomputeCountdowns();
    } catch (e) {
      print('[ERROR] PredictionController: Error getting upcoming matches: $e');
      errorMessage.value = e.toString();
    } finally {
      _isMatchesLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  void updateFilteredMatches() {
    final now = DateTime.now();
    final windowEnd = now.add(const Duration(hours: 24));

    final filtered = upcomingMatches.where((match) {
      try {
        final now = DateTime.now();
        final kickoffString = match['kickoff']?.toString();
        if (kickoffString == null) return false;
        final kickoff = DateTime.parse(kickoffString).toLocal();

        // 1. Filter out HIDDEN matches
        if (match['isHidden'] == true) return false;

        // 2. Strict Per-Match Authority: Trust the backend's canPredict flag
        // if the match is in the future and open, it stays in the list
        return match['canPredict'] == true && kickoff.isAfter(now);
      } catch (_) {
        return false;
      }
    }).toList();

    // Requirement #2c: Lock to the SAME gameweek (the first one found in the upcoming list)
    if (filtered.isNotEmpty) {
      // Find the week (gameweek) of the first available match
      final dynamic firstWeek = filtered.first['week'];

      // Remove all matches that belong to a different gameweek
      filtered.removeWhere((match) {
        final dynamic matchWeek = match['week'];
        return matchWeek != firstWeek;
      });
    }

    filteredMatchesForPrediction.assignAll(filtered);

    // Update authoritative window state based strictly on match availability
    isAuthWindowOpen.value = filteredMatchesForPrediction.isNotEmpty;
  }

  // Prediction Stats Methods

  /// Get user's prediction stats
  Future<void> getPredictionStats({bool silent = false}) async {
    try {
      if (!silent) {
        _isStatsLoading.value = true;
        _updateMasterLoadingState();
      }
      clearError();

      final stats = await _predictionService.getPredictionStats();
      predictionStats.value = stats;
    } catch (e) {
      print('Error getting prediction stats: $e');
      errorMessage.value = _standardizeErrorMessage(e);
    } finally {
      _isStatsLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  /// Get prediction settings and authoritative status
  Future<void> getPredictionSettings({bool silent = false}) async {
    try {
      // 1. Get Global Status (Admin Overrides)
      final settings = await _predictionService.getPredictionSettings();

      // Normalize status (Sync with real-time listener logic)
      String rawStatus = settings['status'] ?? 'auto_24h';
      if (rawStatus == 'auto') rawStatus = 'auto_24h';
      if (rawStatus == 'open') rawStatus = 'forced_open';
      if (rawStatus == 'closed') rawStatus = 'forced_closed';

      predictionStatus.value = rawStatus;
      administrativeReason.value = (settings['reason'] ?? '').toString();

      // Extract timestamps
      predictionOpeningTime.value = parseAdminDateTime(
        settings['predictionOpeningTime'],
      );
      predictionClosingTime.value = parseAdminDateTime(
        settings['predictionClosingTime'],
      );

      // Update authoritative window state based on match availability
      isAuthWindowOpen.value = filteredMatchesForPrediction.isNotEmpty;

      print(
        '[SUCCESS] PredictionController: Initial Status=$rawStatus, AuthOpen=${isAuthWindowOpen.value}',
      );

      // Refresh matches to apply new filters
      updateFilteredMatches();
    } catch (e) {
      print('[ERROR] PredictionController: Error getting settings/status: $e');
    }
  }

  /// Perform aggregate data fetch
  Future<void> loadAllPredictionData({
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    // Guard against multiple concurrent calls to global load
    if (isLoading.value && !forceRefresh) {
      print(
        '[INFO] PredictionController: loadAllPredictionData ignored (already loading)',
      );
      return;
    }

    try {
      if (!silent) {
        // Update individual loading indicators
        _isMatchesLoading.value = true;
        _isWeeklyPredictionsLoading.value = true;
        _isSeasonWinnerLoading.value = true;
        _isStatsLoading.value = true;
        _updateMasterLoadingState();
      }

      if (!silent) {
        clearError();
        predictionBootstrapError.value = '';
        print('🔮 PredictionController: Orchestrating global data load...');
      }

      final stopwatch = Stopwatch()..start();

      // Run multiple fetches in parallel with a single global timeout
      await Future.wait([
        getUpcomingMatchesForPrediction(
          silent: true,
          forceRefresh: forceRefresh,
        ),
        getWeeklyMatchPredictionsByLeague(silent: true),
        getSeasonWinnerPrediction(silent: true),
        getPredictionStats(silent: true),
        getPremierLeagueTeams(
          silent: silent,
        ), // Added teams loading for season winner screen
        getPredictionSettings(silent: true),
      ]).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          print(
            '[WARNING] PredictionController: Global load timed out after 30s',
          );
          return [];
        },
      );

      print(
        '🔮 PredictionController: Global load completed in ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (e) {
      print('[ERROR] PredictionController: Global load failed: $e');
      errorMessage.value = _standardizeErrorMessage(e);
      predictionBootstrapError.value =
          'Unable to load prediction data. Please try again.';
    } finally {
      _isMatchesLoading.value = false;
      _isWeeklyPredictionsLoading.value = false;
      _isSeasonWinnerLoading.value = false;
      _isStatsLoading.value = false;
      _isTeamsLoading.value = false;
      _updateMasterLoadingState();

      if (!silent) {
        hasBootstrappedPredictions.value = true;
        isInitialPredictionsLoad.value = false;
      }
      print('🔮 PredictionController: All loading states resolved');
    }
  }

  /// Get prediction leaderboard
  Future<void> getLeaguePredictionLeaderboard() async {
    try {
      _isStatsLoading.value = true;
      _updateMasterLoadingState();
      clearError();

      final leaderboard = await _predictionService
          .getLeaguePredictionLeaderboard();
      predictionLeaderboard.assignAll(leaderboard);
    } catch (e) {
      errorMessage.value = _standardizeErrorMessage(e);
    } finally {
      _isStatsLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  // Helper Methods

  /// Standardizes technical error messages for the UI
  String _standardizeErrorMessage(dynamic error) {
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('closed by administration') ||
        errorString.contains('forced_closed')) {
      return 'Predictions are currently locked. Please stay tuned for the next round.';
    }

    if (errorString.contains('not open yet') ||
        errorString.contains('opens 24 hours')) {
      return 'The prediction window is not yet open. It opens 24 hours before kickoff.';
    }

    if (errorString.contains('already has a prediction') ||
        errorString.contains('already exists')) {
      return 'You have already placed a prediction for this match.';
    }

    if (errorString.contains('season winner prediction is locked') ||
        errorString.contains('already submitted one')) {
      return 'Your season winner pick is locked after your first submission.';
    }

    if (errorString.contains('cannot be edited after submission')) {
      return 'Season winner predictions cannot be changed after you submit.';
    }

    if (errorString.contains('no upcoming matches')) {
      return 'No upcoming matches are currently available for prediction.';
    }

    if (errorString.contains('validation failed') ||
        errorString.contains('invalid score')) {
      return 'Please check your prediction details and try again.';
    }

    if (errorString.contains('network error') ||
        errorString.contains('failed to connect')) {
      return 'Connection issue detected. Please check your internet and try again.';
    }

    if (errorString.contains('unauthorized') ||
        errorString.contains('permission-denied')) {
      return 'Session expired. Please sign in again to continue.';
    }

    // Default fallback for any other errors
    return 'A momentary error occurred. Please try again shortly.';
  }

  /// Check if user has already predicted for a specific match
  bool hasPredictedForMatch(String matchId) {
    return weeklyPredictions.any((prediction) => prediction.matchId == matchId);
  }

  /// Get user's prediction for a specific match
  WeeklyMatchPrediction? getPredictionForMatch(String matchId) {
    try {
      return weeklyPredictions.firstWhere(
        (prediction) => prediction.matchId == matchId,
      );
    } catch (e) {
      return null;
    }
  }

  /// Get predictions for a specific gameweek
  List<WeeklyMatchPrediction> getPredictionsForGameweek(int gameweek) {
    // This would need to be implemented based on how gameweek is stored
    // For now, returning all predictions
    return weeklyPredictions.toList();
  }

  /// Get upcoming matches that user hasn't predicted yet
  List<Map<String, dynamic>> getUnpredictedUpcomingMatches() {
    return upcomingMatches.where((match) {
      final matchId = match['matchId'] as String;
      return !hasPredictedForMatch(matchId);
    }).toList();
  }

  /// Refresh all data
  Future<void> refreshLeagueData() async {
    await Future.wait([
      getSeasonWinnerPrediction(),
      getWeeklyMatchPredictionsByLeague(),
      getUpcomingMatchesForPrediction(),
      getPredictionStats(),
      getLeaguePredictionLeaderboard(),
    ]);
  }

  /// Reset all prediction state variables
  void clearAllData() {
    try {
      print('[INFO] PredictionController: Clearing all prediction data...');

      // Clear all reactive variables
      isLoading.value = false;
      isCreatingPrediction.value = false;
      currentSeasonPrediction.value = null;
      seasonPredictions.clear();
      weeklyPredictions.clear();
      upcomingMatches.clear();
      predictionStats.value = null;
      predictionLeaderboard.clear();
      errorMessage.value = '';

      print('[SUCCESS] PredictionController: All prediction data cleared');
    } catch (e) {
      print('[ERROR] PredictionController: Error clearing data: $e');
    }
  }

  /// Create advanced prediction
  Future<bool> createAdvancedPrediction({
    required String matchId,
    required String homeTeamId,
    required String homeTeamName,
    required String awayTeamId,
    required String awayTeamName,
    required DateTime matchKickoff,
    required String predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    required Map<String, dynamic> advancedPredictions,
    required Map<String, int> confidence,
  }) async {
    try {
      isCreatingPrediction.value = true;
      clearError();

      print(
        '🔮 PredictionController: Creating advanced prediction for match $matchId',
      );

      final prediction = await _predictionService.createAdvancedPrediction(
        matchId: matchId,
        homeTeamId: homeTeamId,
        homeTeamName: homeTeamName,
        awayTeamId: awayTeamId,
        awayTeamName: awayTeamName,
        matchKickoff: matchKickoff,
        predictedResult: predictedResult,
        predictedHomeScore: predictedHomeScore,
        predictedAwayScore: predictedAwayScore,
        advancedPredictions: advancedPredictions,
        confidence: confidence,
      );

      print(
        '🔮 PredictionController: Advanced prediction created successfully: ${prediction.id}',
      );

      // Perform local list update
      final existingIndex = weeklyPredictions.indexWhere(
        (p) => p.id == prediction.id,
      );
      if (existingIndex >= 0) {
        weeklyPredictions[existingIndex] = prediction;
      } else {
        weeklyPredictions.add(prediction);
      }

      // Log to usage logs for admin panel
      try {
        final usageLogging = Get.find<UsageLoggingService>();
        await usageLogging.logAction(
          'advanced_prediction_create',
          screen: 'weekly_match_prediction',
          metadata: {
            'matchId': matchId,
            'homeTeam': homeTeamName,
            'awayTeam': awayTeamName,
            'predictedResult': predictedResult,
            'hasScore':
                predictedHomeScore != null && predictedAwayScore != null,
            'advancedOptions': advancedPredictions.keys.toList(),
          },
        );
      } catch (e) {
        print('[WARNING] Failed to log advanced prediction to usage logs: $e');
      }

      return true;
    } catch (e) {
      final error = e.toString();
      print(
        '[ERROR] PredictionController: Error creating advanced prediction: $error',
      );
      errorMessage.value = _standardizeErrorMessage(e);

      // Refresh prediction settings upon specific error conditions
      if (error.contains('closed') ||
          error.contains('administration') ||
          error.contains('forced_closed') ||
          error.contains('window') ||
          error.contains('kickoff') ||
          error.contains('unavailable')) {
        print(
          '🔮 PredictionController: Refreshing status due to closed window error: $error',
        );
        await getPredictionSettings(silent: true);
      }
      return false;
    } finally {
      isCreatingPrediction.value = false;
    }
  }

  /// Get prediction options for a match
  Future<Map<String, dynamic>?> getPredictionOptions(String matchId) async {
    try {
      _isMatchesLoading.value = true;
      _updateMasterLoadingState();
      clearError();

      print(
        '🔮 PredictionController: Getting prediction options for match $matchId',
      );

      final options = await _predictionService.getPredictionOptions(matchId);

      print(
        '🔮 PredictionController: Retrieved prediction options successfully',
      );
      return options;
    } catch (e) {
      print(
        '[ERROR] PredictionController: Error getting prediction options: $e',
      );
      errorMessage.value = _standardizeErrorMessage(e);
      return null;
    } finally {
      _isMatchesLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  DateTime? parseAdminDateTime(dynamic value) {
    if (value == null) return null;
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    if (value is Map<String, dynamic>) {
      return DateTime.fromMillisecondsSinceEpoch(
        ((value['_seconds'] as int?) ??
                    (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                1000 +
            (((value['_nanoseconds'] as int?) ?? 0) / 1000000).round(),
      ).toLocal();
    }
    // Handle the case where it might be a Timestamp but we can't use the type name easily if lints fail
    try {
      // ignore: avoid_dynamic_calls
      return value.toDate().toLocal();
    } catch (_) {
      return DateTime.tryParse(value.toString())?.toLocal();
    }
  }
}
