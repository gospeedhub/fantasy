import '../models/prediction_result_model.dart';
import '../services/direct_firestore_service.dart';
import '../constants/firestore_collections.dart';
import '../services/auth_service.dart';
import 'package:get/get.dart';

class PredictionResultService {
  final DirectFirestoreService _firestoreService = DirectFirestoreService();
  AuthService get _authService => Get.find<AuthService>();

  /// Load prediction results from Firestore for the current user
  Future<PredictionResultState> loadPredictionResults() async {
    try {
      // Get current user ID
      final currentUser = _authService.user.value;
      print('[DEBUG] PredictionResultService: AuthService user state: ${currentUser?.uid}');
      print('[DEBUG] PredictionResultService: AuthService user email: ${currentUser?.email}');
      
      if (currentUser == null) {
        print('[ERROR] PredictionResultService: User not authenticated - AuthService.user.value is null');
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

      print('[PredictionResultService] Loaded ${seasonPredictions.length} season predictions and ${weeklyPredictions.length} weekly predictions');
      
      if (seasonPredictions.isEmpty && weeklyPredictions.isEmpty) {
        print('[WARNING] PredictionResultService: No predictions found for user $userId');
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

      print('[DEBUG] _loadSeasonPredictions: Found ${snapshot.docs.length} season predictions');
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'season',
          title: 'Season Winner Prediction',
          subtitle: data['predictedTeamName'] ?? 'Unknown Team',
          prediction: data['predictedTeamName'] ?? 'Unknown Team',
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

  /// Load weekly match predictions from Firestore for a specific user
  Future<List<PredictionResult>> _loadWeeklyPredictions(String userId) async {
    try {
      print('[DEBUG] _loadWeeklyPredictions: Querying for user $userId');
      final snapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.weeklyMatchPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      print('[DEBUG] _loadWeeklyPredictions: Found ${snapshot.docs.length} weekly predictions');
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return PredictionResult(
          id: doc.id,
          type: 'weekly',
          title: 'Weekly Prediction',
          subtitle: '${data['homeTeamName'] ?? 'Home'} vs ${data['awayTeamName'] ?? 'Away'}',
          prediction: _formatMatchPrediction(data),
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
    final homeScore = data['predictedHomeScore'];
    final awayScore = data['predictedAwayScore'];
    
    // If both scores are provided, show them
    if (homeScore != null && awayScore != null) {
      return '$homeScore - $awayScore';
    }
    
    // Otherwise, show just the result
    final result = data['predictedResult'] ?? 'UNKNOWN';
    return result.replaceAll('_', ' ');
  }

  /// Parse Firestore timestamp to DateTime
  DateTime _parseDateTime(dynamic timestamp) {
    if (timestamp == null) {
      print('[WARNING] _parseDateTime: timestamp is null, using current time');
      return DateTime.now();
    }
    
    // Handle Firestore Timestamp objects
    if (timestamp is Map<String, dynamic>) {
      if (timestamp.containsKey('_seconds') && timestamp.containsKey('_nanoseconds')) {
        return DateTime.fromMillisecondsSinceEpoch(
          (timestamp['_seconds'] as int) * 1000 + 
          ((timestamp['_nanoseconds'] as int) / 1000000).round()
        );
      }
    }
    
    // Handle ISO8601 strings (from prediction models)
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp);
      } catch (e) {
        print('[WARNING] _parseDateTime: Failed to parse ISO8601 string "$timestamp": $e');
      }
    }
    
    print('[WARNING] _parseDateTime: Unknown timestamp format, using current time. Type: ${timestamp.runtimeType}, Value: $timestamp');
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
