import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/knockout_match_model.dart';
import '../models/knockout_team_model.dart';
import '../models/user_bracket_prediction_model.dart';
import '../services/knockout_bracket_service.dart';
import '../services/toast_service.dart';
import '../services/usage_logging_service.dart';
import '../services/activity_tracking_service.dart';

class KnockoutBracketController extends GetxController {
  final KnockoutBracketService _service = Get.find<KnockoutBracketService>();
  final UsageLoggingService _usageLogger = Get.find<UsageLoggingService>();
  final ActivityTrackingService _activityTracker =
      Get.find<ActivityTrackingService>();

  final RxList<KnockoutMatch> matches = <KnockoutMatch>[].obs;
  final RxList<KnockoutTeam> allTeams = <KnockoutTeam>[].obs;
  final RxMap<String, String> userPredictions = <String, String>{}.obs;
  final RxBool isLoading = true.obs;
  final RxBool isSaving = false.obs;
  final RxBool isPredictionsMode = true.obs;
  final RxSet<String> savedMatchIds = <String>{}.obs;
  final Map<String, String> _originalPredictions = {};
  bool _streamsInitialized = false;

  @override
  void onInit() {
    super.onInit();
    loadBracketData();
    _trackBracketView();
  }

  void _trackBracketView() {
    _usageLogger.logScreenView('fifa_bracket');
    _activityTracker.trackScreenView('fifa_bracket');
  }

  Future<void> loadBracketData() async {
    isLoading.value = true;
    try {
      // Fetch matches and user predictions in parallel
      final results = await Future.wait([
        _service.getKnockoutMatches(),
        _service.getUserBracketPrediction(),
      ]);

      final fetchedMatches = results[0] as List<KnockoutMatch>;
      final prediction = results[1] as UserBracketPrediction?;

      matches.assignAll(
        fetchedMatches.isEmpty ? _generateDefaultBracket() : fetchedMatches,
      );

      if (prediction != null) {
        userPredictions.assignAll(prediction.predictions);
        savedMatchIds.assignAll(prediction.predictions.keys);
        _originalPredictions.clear();
        _originalPredictions.addAll(prediction.predictions);
      } else {
        _originalPredictions.clear();
      }
    } catch (e) {
      _usageLogger.logError(
        'bracket_load_failed',
        metadata: {'error': e.toString()},
      );
      if (matches.isEmpty) matches.assignAll(_generateDefaultBracket());
    } finally {
      isLoading.value = false;
      // Bind real-time streams only once, after the initial data is in place
      if (!_streamsInitialized) {
        _streamsInitialized = true;
        matches.bindStream(
          _service.getKnockoutMatchesStream().map((list) {
            return list.isEmpty ? _generateDefaultBracket() : list;
          }),
        );
        allTeams.bindStream(_service.getAllTeamsStream());
      }
    }
  }

  void updatePrediction(String matchId, String teamId) {
    if (!isPredictionsMode.value) return;
    if (savedMatchIds.contains(matchId)) {
      Get.snackbar(
        'Locked',
        'This prediction has already been saved and cannot be changed.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    userPredictions[matchId] = teamId;

    _usageLogger.logAction(
      'prediction_drag',
      metadata: {'matchId': matchId, 'teamId': teamId},
    );
    _activityTracker.trackUserInteraction('bracket_prediction');

    // Auto-propagate winner to the next match if possible
    final match = matches.firstWhere((m) => m.id == matchId);
    if (match.nextMatchId != null) {
      // Note: Full propagation logic will be handled in the UI/Service to ensure
      // that changing an early round winner clears subsequent round predictions for that branch.
    }
  }

  void clearPrediction(String matchId) {
    if (!isPredictionsMode.value) return;
    if (savedMatchIds.contains(matchId)) return;
    userPredictions.remove(matchId);
  }

  bool get hasUnsavedChanges {
    if (userPredictions.length != _originalPredictions.length) return true;
    for (final entry in userPredictions.entries) {
      if (_originalPredictions[entry.key] != entry.value) {
        return true;
      }
    }
    return false;
  }

  Future<void> savePredictions() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Confirm Predictions'),
        content: const Text(
          'Are you sure you want to save these predictions? Once saved, they will be LOCKED and cannot be changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    isSaving.value = true;
    try {
      final prediction = UserBracketPrediction(
        userId: '', // Service handles user ID
        predictions: userPredictions,
        lastUpdated: DateTime.now(),
        isFinalized: true, 
      );
      await _service.saveUserBracketPrediction(prediction);

      // Lock all current predictions
      savedMatchIds.addAll(userPredictions.keys);

      // Update original predictions to match newly saved state
      _originalPredictions.clear();
      _originalPredictions.addAll(userPredictions);

      _usageLogger.logAction(
        'predictions_save_success',
        metadata: {'predictionCount': userPredictions.length},
      );

      ToastService.showSuccess('Predictions saved and locked');
    } catch (e) {
      _usageLogger.logError(
        'predictions_save_failed',
        metadata: {'error': e.toString()},
      );
      ToastService.showError('Failed to save predictions');
    } finally {
      isSaving.value = false;
    }
  }

  List<KnockoutMatch> _generateDefaultBracket() {
    List<KnockoutMatch> list = [];

    // Round of 32 (16 matches)
    for (int i = 1; i <= 16; i++) {
      list.add(
        KnockoutMatch(
          id: 'r32_m$i',
          round: BracketRound.r32,
          positionIndex: i,
          nextMatchId: 'r16_m${(i + 1) ~/ 2}',
          isTeam1InNextMatch: i % 2 != 0,
        ),
      );
    }

    // Round of 16 (8 matches)
    for (int i = 1; i <= 8; i++) {
      list.add(
        KnockoutMatch(
          id: 'r16_m$i',
          round: BracketRound.r16,
          positionIndex: i + 16,
          nextMatchId: 'qf_m${(i + 1) ~/ 2}',
          isTeam1InNextMatch: i % 2 != 0,
        ),
      );
    }

    // Quarter-finals (4 matches)
    for (int i = 1; i <= 4; i++) {
      list.add(
        KnockoutMatch(
          id: 'qf_m$i',
          round: BracketRound.qf,
          positionIndex: i + 24,
          nextMatchId: 'sf_m${(i + 1) ~/ 2}',
          isTeam1InNextMatch: i % 2 != 0,
        ),
      );
    }

    // Semi-finals (2 matches)
    for (int i = 1; i <= 2; i++) {
      list.add(
        KnockoutMatch(
          id: 'sf_m$i',
          round: BracketRound.sf,
          positionIndex: i + 28,
          nextMatchId: 'final_m1',
          isTeam1InNextMatch: i % 2 != 0,
        ),
      );
    }

    // Final
    list.add(
      KnockoutMatch(
        id: 'final_m1',
        round: BracketRound.finalMatch,
        positionIndex: 31,
      ),
    );

    return list;
  }

  KnockoutTeam? findTeamById(String teamId) {
    // 1. Search in the global teams list first (most reliable)
    final globalTeam = allTeams.firstWhereOrNull((t) => t.id == teamId);
    if (globalTeam != null) return globalTeam;

    // 2. Fallback: Search in matches
    for (var match in matches) {
      if (match.team1?.id == teamId) return match.team1;
      if (match.team2?.id == teamId) return match.team2;
    }
    return null;
  }
}
