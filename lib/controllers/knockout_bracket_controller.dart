import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  // Prediction Window Config State
  final RxBool isPredictionWindowOpen = true.obs;
  final RxString predictionWindowBannerMessage = ''.obs;
  final Rxn<DateTime> predictionWindowOpensAt = Rxn<DateTime>();
  final Rxn<DateTime> predictionWindowClosesAt = Rxn<DateTime>();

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

      // Fetch Bracket Config
      await _fetchBracketConfig();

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
        
        // 1. Listen to Matches
        matches.bindStream(
          _service.getKnockoutMatchesStream().map((list) {
            return list.isEmpty ? _generateDefaultBracket() : list;
          }),
        );

        // 2. Listen to All Teams
        allTeams.bindStream(_service.getAllTeamsStream());

        // 3. Listen to Bracket Configuration (Opening/Closing windows)
        FirebaseFirestore.instance
            .collection('systemConfig')
            .doc('bracket')
            .snapshots()
            .listen((doc) {
          if (doc.exists) {
            _updateConfigFromData(doc.data()!);
          }
        });
      }
    }
  }

  Future<void> _fetchBracketConfig() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('systemConfig')
          .doc('bracket')
          .get();
      if (doc.exists) {
        _updateConfigFromData(doc.data()!);
      }
    } catch (e) {
      print('[ERROR] Initial bracket config fetch failed: $e');
    }
  }

  void _updateConfigFromData(Map<String, dynamic> data) {
    try {
      final bool isOpen = data['isPredictionOpen'] ?? false;
      final dynamic rawOpens = data['windowOpensAt'];
      final dynamic rawCloses = data['windowClosesAt'];

      DateTime? opensAt;
      DateTime? closesAt;

      if (rawOpens != null && rawOpens is Timestamp) {
        opensAt = rawOpens.toDate().toLocal();
        predictionWindowOpensAt.value = opensAt;
      }
      if (rawCloses != null && rawCloses is Timestamp) {
        closesAt = rawCloses.toDate().toLocal();
        predictionWindowClosesAt.value = closesAt;
      }

      final now = DateTime.now();

      if (!isOpen) {
        isPredictionWindowOpen.value = false;
        predictionWindowBannerMessage.value =
            'Predictions are locked. Enjoy the tournament!';
        return;
      }

      if (opensAt != null && now.isBefore(opensAt)) {
        isPredictionWindowOpen.value = false;
        predictionWindowBannerMessage.value =
            'Window opens on ${opensAt.day}/${opensAt.month}/${opensAt.year}';
        return;
      }

      if (closesAt != null && now.isAfter(closesAt)) {
        isPredictionWindowOpen.value = false;
        predictionWindowBannerMessage.value = 'The prediction window has closed.';
        return;
      }

      isPredictionWindowOpen.value = true;
      if (closesAt != null) {
        predictionWindowBannerMessage.value =
            'Window closes on ${closesAt.day}/${closesAt.month}/${closesAt.year}';
      } else {
        predictionWindowBannerMessage.value = '';
      }
    } catch (e) {
      print('[ERROR] Error updating bracket config from data: $e');
    }
  }

  void updatePrediction(String matchId, String teamId) {
    if (!isPredictionWindowOpen.value) {
      ToastService.showError('The prediction window is currently closed.');
      return;
    }

    final match = matches.firstWhere((m) => m.id == matchId);
    if (match.winnerId != null) {
      ToastService.showError('This match has already been completed.');
      return;
    }

    if (savedMatchIds.contains(matchId)) {
      ToastService.showError('This prediction has already been saved and cannot be changed.');
      return;
    }
    userPredictions[matchId] = teamId;

    _usageLogger.logAction(
      'prediction_drag',
      metadata: {'matchId': matchId, 'teamId': teamId},
    );
    _activityTracker.trackUserInteraction('bracket_prediction');

    // Auto-propagate winner to the next match if possible
    if (match.nextMatchId != null) {
      // Note: Full propagation logic will be handled in the UI/Service to ensure
      // that changing an early round winner clears subsequent round predictions for that branch.
    }
  }

  void clearPrediction(String matchId) {
    if (!isPredictionWindowOpen.value) {
      ToastService.showError('The prediction window is currently closed.');
      return;
    }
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
    // Ultimate failsafe check right before saving
    await _fetchBracketConfig();
    if (!isPredictionWindowOpen.value) {
      ToastService.showError('The prediction window has closed.');
      return;
    }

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
      // Only send new or changed predictions that are not already locked
      final Map<String, String> filteredPredictions = {};
      userPredictions.forEach((key, value) {
        if (!savedMatchIds.contains(key)) {
          filteredPredictions[key] = value;
        }
      });

      if (filteredPredictions.isEmpty) {
        ToastService.showInfo('No new predictions to save');
        isSaving.value = false;
        return;
      }

      final prediction = UserBracketPrediction(
        userId: FirebaseAuth.instance.currentUser?.uid ?? '',
        predictions: filteredPredictions,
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
      // Clean up the error message from Exception
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      ToastService.showError('Failed to save predictions: $errorMsg');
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
