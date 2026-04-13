import '../models/prediction_result_model.dart';
import '../services/direct_firestore_service.dart';
import '../constants/firestore_collections.dart';
import '../services/auth_service.dart';
import 'package:get/get.dart';

class PredictionResultService {
  final DirectFirestoreService _firestoreService = DirectFirestoreService();
  AuthService get _authService => Get.find<AuthService>();

  static String? _optionalTeamId(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  /// Load prediction results from Firestore for the current user
  Future<PredictionResultState> loadPredictionResults() async {
    try {
      // Get current user ID
      final currentUser = _authService.user.value;
      print(
        '[DEBUG] PredictionResultService: AuthService user state: ${currentUser?.uid}',
      );
      print(
        '[DEBUG] PredictionResultService: AuthService user email: ${currentUser?.email}',
      );

      if (currentUser == null) {
        print(
          '[ERROR] PredictionResultService: User not authenticated - AuthService.user.value is null',
        );
        return PredictionResultState(
          isLoading: false,
          errorMessage: 'User not authenticated',
        );
      }

      final userId = currentUser.uid;
      print('[PredictionResultService] Loading predictions for user: $userId');

      // Load data from both collections in parallel
      final results = await Future.wait([
        _loadSeasonPredictions(userId),
        _loadWeeklyPredictions(userId),
      ]);

      final seasonPredictions = results[0];
      final weeklyPredictions = results[1];

      print(
        '[PredictionResultService] Loaded ${seasonPredictions.length} season predictions and ${weeklyPredictions.length} weekly predictions',
      );

      if (seasonPredictions.isEmpty && weeklyPredictions.isEmpty) {
        print(
          '[WARNING] PredictionResultService: No predictions found for user $userId',
        );
        print('[DEBUG] This could mean:');
        print('[DEBUG] 1. User has not made any predictions yet');
        print('[DEBUG] 2. Predictions exist but for different user ID');
        print('[DEBUG] 3. Firestore query is not working correctly');
      }

      // Combine all predictions for the "All" tab
      final allPredictions = [...seasonPredictions, ...weeklyPredictions];

      // Sort by creation date (newest first) - manual sorting since we removed orderBy
      allPredictions.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return PredictionResultState(
        allPredictions: allPredictions,
        seasonPredictions: seasonPredictions,
        weeklyPredictions: weeklyPredictions,
        isLoading: false,
        errorMessage: '',
      );
    } catch (e) {
      print('[PredictionResultService] Error loading predictions: $e');
      return PredictionResultState(
        isLoading: false,
        errorMessage: 'Failed to load prediction results: $e',
      );
    }
  }

  /// Load season winner predictions from Firestore for a specific user
  Future<List<PredictionResult>> _loadSeasonPredictions(String userId) async {
    try {
      print('[DEBUG] _loadSeasonPredictions: Querying for user $userId');
      final snapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.seasonWinnerPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      print(
        '[DEBUG] _loadSeasonPredictions: Found ${snapshot.docs.length} season predictions',
      );

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'season',
          title: 'Season Winner Prediction',
          subtitle: data['predictedTeamName'] ?? 'Pending',
          prediction: data['predictedTeamName'] ?? 'Pending',
          actualResult: data['actualTeamName'], // Add actual result
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null
              ? _parseDateTime(data['updatedAt'])
              : null,
          status: _getPredictionStatus(data),
          iconName: 'emoji_events',
          colorName: 'blue',
          predictedTeamId: _optionalTeamId(data['predictedTeamId']),
        );
      }).toList();
    } catch (e) {
      print('Error loading season predictions: $e');
      return [];
    }
  }

  /// Load weekly match predictions from Firestore for a specific user
  Future<List<PredictionResult>> _loadWeeklyPredictions(String userId) async {
    try {
      print('[DEBUG] _loadWeeklyPredictions: Querying for user $userId');
      final snapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.weeklyMatchPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      print(
        '[DEBUG] _loadWeeklyPredictions: Found ${snapshot.docs.length} weekly predictions',
      );

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'weekly',
          title: 'Weekly Prediction',
          subtitle:
              '${data['homeTeamName'] ?? 'Home'} vs ${data['awayTeamName'] ?? 'Away'}',
          prediction: _formatMatchPrediction(data),
          actualResult: _formatActualMatchResult(data), // Add actual result
          predictedHomeScore: data['predictedHomeScore'],
          predictedAwayScore: data['predictedAwayScore'],
          actualHomeScore: data['actualHomeScore'],
          actualAwayScore: data['actualAwayScore'],
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null
              ? _parseDateTime(data['updatedAt'])
              : null,
          status: _getPredictionStatus(data),
          iconName: 'sports_soccer',
          colorName: 'orange',
          moreOptions:
              data['moreOptions'] ??
              data['advancedPredictions'], // Handle both field names
          actualMoreOptions: _formatActualMoreOptions(
            data,
          ), // Add actual more options
          homeTeamId: _optionalTeamId(data['homeTeamId']),
          awayTeamId: _optionalTeamId(data['awayTeamId']),
        );
      }).toList();
    } catch (e) {
      print('Error loading weekly predictions: $e');
      return [];
    }
  }

  /// Determine prediction status based on data
  String _getPredictionStatus(Map<String, dynamic> data) {
    // For seasonal predictions
    if (data['predictedTeamName'] != null) {
      if (data['isCorrect'] == true) return 'correct';
      if (data['isCorrect'] == false &&
          data['actualTeamName'] != null &&
          data['actualTeamName'].toString().isNotEmpty) {
        return 'incorrect';
      }
      return 'pending';
    }

    // For weekly predictions
    // robustly derive the outcome for both prediction and actual
    final predictedOutcome = _deriveOutcome(data, isActual: false);
    final actualOutcome = _deriveOutcome(data, isActual: true);

    // If we have both outcomes, compare them
    if (predictedOutcome != 'UNKNOWN' && actualOutcome != 'UNKNOWN') {
      return predictedOutcome == actualOutcome ? 'correct' : 'incorrect';
    }

    // If we rely on manual string matching (fallback)
    final predictedResult = data['predictedResult'];
    final actualResult = data['actualResult'];

    if (actualResult != null || _hasActualScores(data)) {
      // If we have actual data but failed to match outcomes via parsing:

      // 1. Exact string match fallback
      if (predictedResult != null &&
          actualResult != null &&
          predictedResult.toString() == actualResult.toString()) {
        return 'correct';
      }

      // 2. Trust isCorrect if it's explicitly true (as a last resort safety net)
      // mostly for edge cases where our parsing logic might fail but backend knew better
      if (data['isCorrect'] == true) return 'correct';

      // Otherwise, if we have actual results but couldn't match them, it's incorrect
      return 'incorrect';
    }

    return 'pending';
  }

  bool _hasActualScores(Map<String, dynamic> data) {
    return data['actualHomeScore'] != null && data['actualAwayScore'] != null;
  }

  String _deriveOutcome(Map<String, dynamic> data, {required bool isActual}) {
    final homeKey = isActual ? 'actualHomeScore' : 'predictedHomeScore';
    final awayKey = isActual ? 'actualAwayScore' : 'predictedAwayScore';
    final resultKey = isActual ? 'actualResult' : 'predictedResult';

    // 1. Try Scores
    final home = data[homeKey];
    final away = data[awayKey];
    if (home != null && away != null) {
      final h = int.tryParse(home.toString());
      final a = int.tryParse(away.toString());
      if (h != null && a != null) {
        if (h > a) return 'HOME_WIN';
        if (a > h) return 'AWAY_WIN';
        return 'DRAW';
      }
    }

    // 2. Try Result String
    final result = data[resultKey];
    if (result != null) {
      return _parseResultString(result.toString());
    }

    return 'UNKNOWN';
  }

  String _parseResultString(String result) {
    // Try to parse "Home - Away" score format first (e.g. "2-1")
    if (result.contains('-')) {
      final parts = result.split('-');
      if (parts.length == 2) {
        final home = int.tryParse(parts[0].trim());
        final away = int.tryParse(parts[1].trim());
        if (home != null && away != null) {
          if (home > away) return 'HOME_WIN';
          if (away > home) return 'AWAY_WIN';
          return 'DRAW';
        }
      }
    }

    final upper = result.toUpperCase();
    if (upper.contains('HOME')) return 'HOME_WIN';
    if (upper.contains('AWAY')) return 'AWAY_WIN';
    if (upper.contains('DRAW')) return 'DRAW';

    return 'UNKNOWN';
  }

  /// Format match prediction score
  String _formatMatchPrediction(Map<String, dynamic> data) {
    final homeScore = data['predictedHomeScore'];
    final awayScore = data['predictedAwayScore'];

    // If both scores are provided, show them
    if (homeScore != null && awayScore != null) {
      return '$homeScore - $awayScore';
    }

    // Otherwise, show just the result
    final result = data['predictedResult'] ?? 'Pending';
    return result == 'Pending' ? result : result.replaceAll('_', ' ');
  }

  /// Format actual match result
  String _formatActualMatchResult(Map<String, dynamic> data) {
    final actualHomeScore = data['actualHomeScore'];
    final actualAwayScore = data['actualAwayScore'];

    // If both actual scores are provided, show them
    if (actualHomeScore != null && actualAwayScore != null) {
      return '$actualHomeScore - $actualAwayScore';
    }

    // Otherwise, show just the actual result
    final actualResult = data['actualResult'] ?? 'Pending';
    return actualResult == 'Pending'
        ? actualResult
        : actualResult.replaceAll('_', ' ');
  }

  /// Format actual more options results
  Map<String, dynamic>? _formatActualMoreOptions(Map<String, dynamic> data) {
    final matchStats = data['matchStats'];
    final moreOptions = data['moreOptions'] ?? data['advancedPredictions'];

    if (moreOptions == null || moreOptions.isEmpty) {
      return null;
    }

    final actualHomeScore = data['actualHomeScore'] ?? 0;
    final actualAwayScore = data['actualAwayScore'] ?? 0;
    final totalGoals = actualHomeScore + actualAwayScore;
    final bothTeamsScored = actualHomeScore > 0 && actualAwayScore > 0;

    // Only include actual results for options that were actually predicted
    final actualResults = <String, dynamic>{};

    if (moreOptions.containsKey('totalGoals')) {
      actualResults['totalGoals'] = totalGoals;
    }

    if (moreOptions.containsKey('bothTeamsToScore')) {
      actualResults['bothTeamsToScore'] = bothTeamsScored;
    }

    if (moreOptions.containsKey('corners')) {
      // Try to get corners from matchStats, or use a default value
      final corners = matchStats != null
          ? (matchStats['totalCorners'] ?? 0)
          : 0;
      actualResults['corners'] = corners;
    }

    return actualResults.isNotEmpty ? actualResults : null;
  }

  /// Parse Firestore timestamp to DateTime
  DateTime _parseDateTime(dynamic timestamp) {
    if (timestamp == null) {
      print('[WARNING] _parseDateTime: timestamp is null, using current time');
      return DateTime.now();
    }

    // Handle Firestore Timestamp objects
    if (timestamp is Map<String, dynamic>) {
      if (timestamp.containsKey('_seconds') &&
          timestamp.containsKey('_nanoseconds')) {
        return DateTime.fromMillisecondsSinceEpoch(
          (timestamp['_seconds'] as int) * 1000 +
              ((timestamp['_nanoseconds'] as int) / 1000000).round(),
        );
      }
    }

    // Handle ISO8601 strings (from prediction models)
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp);
      } catch (e) {
        print(
          '[WARNING] _parseDateTime: Failed to parse ISO8601 string "$timestamp": $e',
        );
      }
    }

    print(
      '[WARNING] _parseDateTime: Unknown timestamp format, using current time. Type: ${timestamp.runtimeType}, Value: $timestamp',
    );
    return DateTime.now();
  }

  /// Refresh prediction results
  Future<PredictionResultState> refreshPredictionResults() async {
    return await loadPredictionResults();
  }

  /// Get prediction statistics
  Map<String, int> getPredictionStats(List<PredictionResult> predictions) {
    int total = predictions.length;
    int correct = predictions.where((p) => p.status == 'correct').length;
    int incorrect = predictions.where((p) => p.status == 'incorrect').length;
    int pending = predictions.where((p) => p.status == 'pending').length;
    int totalPoints = predictions.fold(0, (sum, p) => sum + p.pointsAwarded);

    return {
      'total': total,
      'correct': correct,
      'incorrect': incorrect,
      'pending': pending,
      'totalPoints': totalPoints,
    };
  }
}
