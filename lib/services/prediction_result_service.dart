import '../models/prediction_result_model.dart';
import '../services/direct_firestore_service.dart';

class PredictionResultService {
  final DirectFirestoreService _firestoreService = DirectFirestoreService();

  /// Load all prediction results from Firestore
  Future<PredictionResultState> loadPredictionResults() async {
    try {
      // Load data from both collections in parallel
      final results = await Future.wait([
        _loadSeasonPredictions(),
        _loadWeeklyPredictions(),
      ]);

      final seasonPredictions = results[0];
      final weeklyPredictions = results[1];

      // Combine all predictions for the "All" tab
      final allPredictions = [...seasonPredictions, ...weeklyPredictions];
      
      // Sort by creation date (newest first)
      allPredictions.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return PredictionResultState(
        allPredictions: allPredictions,
        seasonPredictions: seasonPredictions,
        weeklyPredictions: weeklyPredictions,
        isLoading: false,
        errorMessage: '',
      );
    } catch (e) {
      return PredictionResultState(
        isLoading: false,
        errorMessage: 'Failed to load prediction results: $e',
      );
    }
  }

  /// Load season winner predictions from Firestore
  Future<List<PredictionResult>> _loadSeasonPredictions() async {
    try {
      final snapshot = await _firestoreService.firestore
          .collection('seasonWinnerPredictions')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'season',
          title: 'Season Winner Prediction',
          subtitle: data['predictedTeamName'] ?? 'Unknown Team',
          prediction: data['predictedTeamName'] ?? 'Unknown Team',
          reason: data['reason'] ?? '',
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null ? _parseDateTime(data['updatedAt']) : null,
          status: _getPredictionStatus(data),
          iconName: 'emoji_events',
          colorName: 'blue',
        );
      }).toList();
    } catch (e) {
      print('Error loading season predictions: $e');
      return [];
    }
  }

  /// Load weekly match predictions from Firestore
  Future<List<PredictionResult>> _loadWeeklyPredictions() async {
    try {
      final snapshot = await _firestoreService.firestore
          .collection('weeklyMatchPredictions')
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'weekly',
          title: 'Match Prediction',
          subtitle: '${data['homeTeamName'] ?? 'Home'} vs ${data['awayTeamName'] ?? 'Away'}',
          prediction: _formatMatchPrediction(data),
          reason: data['reason'] ?? '',
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null ? _parseDateTime(data['updatedAt']) : null,
          status: _getPredictionStatus(data),
          iconName: 'sports_soccer',
          colorName: 'orange',
        );
      }).toList();
    } catch (e) {
      print('Error loading weekly predictions: $e');
      return [];
    }
  }

  /// Determine prediction status based on data
  String _getPredictionStatus(Map<String, dynamic> data) {
    if (data['isCorrect'] == true) return 'correct';
    if (data['isCorrect'] == false && data['actualResult'] != null) return 'incorrect';
    return 'pending';
  }

  /// Format match prediction score
  String _formatMatchPrediction(Map<String, dynamic> data) {
    final homeScore = data['predictedHomeScore'] ?? 0;
    final awayScore = data['predictedAwayScore'] ?? 0;
    return '$homeScore - $awayScore';
  }

  /// Parse Firestore timestamp to DateTime
  DateTime _parseDateTime(dynamic timestamp) {
    if (timestamp == null) return DateTime.now();
    if (timestamp is Map<String, dynamic>) {
      return DateTime.fromMillisecondsSinceEpoch(
        (timestamp['_seconds'] as int) * 1000 + 
        ((timestamp['_nanoseconds'] as int) / 1000000).round()
      );
    }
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
