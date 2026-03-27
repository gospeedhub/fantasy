import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/prediction_model.dart';
import '../services/prediction_service.dart';
import '../services/usage_logging_service.dart';
import '../services/toast_service.dart';

class PredictionController extends GetxController {
  // Get PredictionService from dependency graph to allow mocking
  PredictionService get _predictionService => Get.find<PredictionService>();

  // Observable variables
  final RxBool _isWeeklyPredictionsLoading = false.obs;
  final RxBool _isSeasonWinnerLoading = false.obs;
  final RxBool _isMatchesLoading = false.obs;
  final RxBool _isStatsLoading = false.obs;
  final RxBool _isTeamsLoading = false.obs;

  // Public getters for loading states
  bool get isWeeklyLoading => _isWeeklyPredictionsLoading.value;
  bool get isSeasonLoading => _isSeasonWinnerLoading.value;
  bool get isMatchesLoading => _isMatchesLoading.value;
  bool get isStatsLoading => _isStatsLoading.value;
  bool get isTeamsLoading => _isTeamsLoading.value;

  // Master loading flag for backward compatibility and global shimmers
  final RxBool isLoading = false.obs;
  // Prediction-screen bootstrap UI state (decoupled from background loading)
  final RxBool isInitialPredictionsLoad = true.obs;
  final RxBool hasBootstrappedPredictions = false.obs;
  final RxString predictionBootstrapError = ''.obs;

  // Helper to update master loading flag based on granular ones
  void _updateMasterLoadingState() {
    isLoading.value = _isWeeklyPredictionsLoading.value ||
        _isSeasonWinnerLoading.value ||
        _isMatchesLoading.value ||
        _isStatsLoading.value ||
        _isTeamsLoading.value;
  }

  final RxBool isCreatingPrediction = false.obs;
  final RxList<Map<String, dynamic>> teams = <Map<String, dynamic>>[].obs;

  // New reactive variables for enhanced features
  final RxList<Map<String, dynamic>> fixturesWithStatus =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> liveMatches = <Map<String, dynamic>>[].obs;
  final RxBool isLiveMode = false.obs;
  final RxString selectedGameweek = ''.obs;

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

  // Prediction Stats
  final Rx<PredictionStats?> predictionStats = Rx<PredictionStats?>(null);
  final RxList<PredictionStats> predictionLeaderboard = <PredictionStats>[].obs;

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
    // REMOVED: _startLiveUpdates() - No periodic polling to reduce Firestore reads
    // Live matches are now updated only via:
    // 1. Manual refresh (pull-to-refresh)
    // 2. When user navigates to live matches screen
    // 3. When user explicitly calls updateLiveMatches()

    // --- Countdown setup ---
    // recompute once on start
    _recomputeCountdowns();

    // 1-second ticker to update countdowns (UI only, no API calls)
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _recomputeCountdowns(),
    );

    // Recompute whenever upcomingMatches changes (fetch completes, etc.)
    _upcomingWatcher = ever<List<Map<String, dynamic>>>(upcomingMatches, (_) {
      _recomputeCountdowns();
    });
  }

  @override
  void onClose() {
    _liveUpdateTimer?.cancel();
    _ticker?.cancel();
    _upcomingWatcher?.dispose();
    super.onClose();
  }

  // REMOVED: Periodic live updates timer
  // Live matches are now updated only via manual refresh to reduce Firestore reads
  // This eliminates ~2.88B reads/month = $1,728/month in costs

  void clearError() {
    errorMessage.value = '';
  }

  // --- Countdown Methods ---

  // Computes time until lock for a match
  Duration timeUntilLock(Map<String, dynamic> match) {
    try {
      final kickoff = DateTime.parse(match['kickoff'].toString());
      final lockAt = kickoff.subtract(_lockDelta);
      final now = DateTime.now();
      final left = lockAt.difference(now);
      if (left.isNegative) return Duration.zero;
      return left;
    } catch (_) {
      // if parsing fails, don't lock
      return const Duration(hours: 9999);
    }
  }

  // Keep your existing method name if you already have one:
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
      return DateTime.parse(kickoffStr);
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
      // Prediction window opens 24 hours before kickoff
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

  /// Check if prediction window is open (within 24 hours of first match kickoff)
  /// Returns true if predictions can be made, false otherwise
  bool isPredictionWindowOpen() {
    final duration = getTimeUntilPredictionWindowOpens();
    if (duration == null) return false;

    // Window is open if we're within 24 hours of kickoff (time until window opens is <= 0)
    // But also check that match hasn't started
    final kickoff = getFirstMatchKickoff();
    if (kickoff == null) return false;

    final now = DateTime.now();
    final timeUntilKickoff = kickoff.difference(now);

    // Window opens 24 hours before kickoff, so if time until kickoff is <= 24 hours and > 0, window is open
    return !timeUntilKickoff.isNegative && timeUntilKickoff.inHours <= 24;
  }

  // Recompute countdowns for all upcoming matches
  void _recomputeCountdowns() {
    final list = upcomingMatches; // RxList<Map<String,dynamic>>
    for (final m in list) {
      countdowns[m['matchId'].toString()] = timeUntilLock(m);
    }
  }

  // New Enhanced Methods

  /// Get Premier League teams
  Future<void> getPremierLeagueTeams() async {
    try {
      debugPrint(
        '[REFRESHING] PredictionController: Starting to load Premier League teams...',
      );
      _isTeamsLoading.value = true;
      _updateMasterLoadingState();

      // Add timeout to prevent infinite loading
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
      debugPrint('[REFRESHING] PredictionController: Teams loading completed');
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
  Future<void> updateLiveMatches() async {
    try {
      _isMatchesLoading.value = true;
      _updateMasterLoadingState();
      final liveMatches = await _predictionService.getLiveMatchUpdates();
      this.liveMatches.assignAll(liveMatches);
    } catch (e) {
      print('Error updating live matches: $e');
    } finally {
      _isMatchesLoading.value = false;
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
      errorMessage.value = e.toString();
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
      errorMessage.value = e.toString();
    } finally {
      if (!silent) {
        _isSeasonWinnerLoading.value = false;
        _updateMasterLoadingState();
      }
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
      errorMessage.value = e.toString();
    } finally {
      _isSeasonWinnerLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  // Weekly Match Prediction Methods

  /// Create a weekly match prediction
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
      errorMessage.value = e.toString();
      return false;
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
      if (!silent) {
        _isWeeklyPredictionsLoading.value = false;
        _updateMasterLoadingState();
      }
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

      // We fetch ALL upcoming matches (filterWithin24Hours: false) to satisfy both banner and screen
      final matches = await _predictionService.getUpcomingMatchesForPrediction(
        filterWithin24Hours: false,
      );

      print(
        '🔮 PredictionController: Retrieved ${matches.length} total upcoming matches',
      );

      // Update the main list
      upcomingMatches.assignAll(matches);

      // Update the filtered list for the predictions screen (within 24h)
      _updateFilteredMatches();

      _recomputeCountdowns();
    } catch (e) {
      print('[ERROR] PredictionController: Error getting upcoming matches: $e');
      errorMessage.value = e.toString();
    } finally {
      if (!silent) {
        _isMatchesLoading.value = false;
        _updateMasterLoadingState();
      }
    }
  }

  void _updateFilteredMatches() {
    final now = DateTime.now();
    final windowEnd = now.add(const Duration(hours: 24));

    final filtered = upcomingMatches.where((match) {
      try {
        final kickoff = DateTime.parse(match['kickoff'].toString());
        // Match must be in the future and within 24 hours
        return kickoff.isAfter(now) && kickoff.isBefore(windowEnd);
      } catch (_) {
        return false;
      }
    }).toList();

    filteredMatchesForPrediction.assignAll(filtered);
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
    } finally {
      if (!silent) {
        _isStatsLoading.value = false;
        _updateMasterLoadingState();
      }
    }
  }

  /// Load all prediction data at once (prevents UI flickering)
  Future<void> loadAllPredictionData({bool forceRefresh = false}) async {
    // Guard against multiple concurrent calls to global load
    if (isLoading.value && !forceRefresh) {
      print(
        '[INFO] PredictionController: loadAllPredictionData ignored (already loading)',
      );
      return;
    }

    try {
      // Set ALL relevant loading flags to true for consistent UI state
      _isMatchesLoading.value = true;
      _isWeeklyPredictionsLoading.value = true;
      _isSeasonWinnerLoading.value = true;
      _isStatsLoading.value = true;
      _updateMasterLoadingState();

      clearError();
      predictionBootstrapError.value = '';

      print('🔮 PredictionController: Orchestrating global data load...');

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
        getPremierLeagueTeams(), // Added teams loading for season winner screen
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
      errorMessage.value = 'Network error. Please try again.';
      predictionBootstrapError.value =
          'Unable to load prediction data. Please try again.';
    } finally {
      // Ensure all specific flags AND the master flag are reset
      _isMatchesLoading.value = false;
      _isWeeklyPredictionsLoading.value = false;
      _isSeasonWinnerLoading.value = false;
      _isStatsLoading.value = false;
      _isTeamsLoading.value = false;
      _updateMasterLoadingState();
      // Bootstrap is one-way: after first attempt, never return to full-screen shimmer.
      hasBootstrappedPredictions.value = true;
      isInitialPredictionsLoad.value = false;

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
      errorMessage.value = e.toString();
    } finally {
      _isStatsLoading.value = false;
      _updateMasterLoadingState();
    }
  }

  // Helper Methods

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

  /// Clear all prediction data (used when user logs out or deletes account)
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

      // Update the list locally instead of full refresh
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

      ToastService.showSuccess('Advanced prediction created successfully!');

      return true;
    } catch (e) {
      print(
        '[ERROR] PredictionController: Error creating advanced prediction: $e',
      );
      errorMessage.value = e.toString();
      ToastService.showError(
        'Failed to create advanced prediction. Please try again.',
      );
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
      errorMessage.value = e.toString();
      return null;
    } finally {
      _isMatchesLoading.value = false;
      _updateMasterLoadingState();
    }
  }
}
