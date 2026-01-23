import '../models/prediction_model.dart';
import '../services/direct_firestore_service.dart';
import '../constants/firestore_collections.dart';
import '../services/auth_service.dart';
import 'package:get/get.dart';

/// Service for direct Firestore access to prediction dashboard data
/// This replaces API dependencies and provides efficient data access
class PredictionDashboardService {
  final DirectFirestoreService _firestoreService = DirectFirestoreService();
  AuthService get _authService => Get.find<AuthService>();

  /// Get current user ID
  String? get _currentUserId {
    final currentUser = _authService.user.value;
    print('[DEBUG] PredictionDashboardService: AuthService user state: ${currentUser?.uid}');
    print('[DEBUG] PredictionDashboardService: AuthService user email: ${currentUser?.email}');
    return currentUser?.uid;
  }

  /// Check if user is authenticated
  bool get isUserAuthenticated {
    return _currentUserId != null;
  }

  /// Get season winner prediction for current user
  Future<SeasonWinnerPrediction?> getSeasonWinnerPrediction() async {
    try {
      final userId = _currentUserId;
      if (userId == null) {
        print('[PredictionDashboardService] No authenticated user');
        return null;
      }

      print('[PredictionDashboardService] Loading season prediction for user: $userId');

      final snapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.seasonWinnerPredictions)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        final data = doc.data();
        
        final prediction = SeasonWinnerPrediction(
          id: doc.id,
          userId: data['userId'] ?? '',
          predictedTeamId: data['predictedTeamId'] ?? '',
          predictedTeamName: data['predictedTeamName'] ?? '',
          predictedGoals: data['predictedGoals'],
          topScorer: data['topScorer'],
          actualGoals: data['actualGoals'],
          actualTopScorer: data['actualTopScorer'],
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null ? _parseDateTime(data['updatedAt']) : null,
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
        );

        print('[PredictionDashboardService] Found season prediction: ${prediction.predictedTeamName}');
        return prediction;
      }

      print('[PredictionDashboardService] No season prediction found');
      return null;
    } catch (e) {
      print('[PredictionDashboardService] Error loading season prediction: $e');
      return null;
    }
  }

  /// Get weekly match predictions for current user
  Future<List<WeeklyMatchPrediction>> getWeeklyMatchPredictions() async {
    try {
      final userId = _currentUserId;
      if (userId == null) {
        print('[PredictionDashboardService] No authenticated user');
        return [];
      }

      print('[PredictionDashboardService] Loading weekly predictions for user: $userId');

      final snapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.weeklyMatchPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      final predictions = snapshot.docs.map((doc) {
        final data = doc.data();
        return WeeklyMatchPrediction(
          id: doc.id,
          userId: data['userId'] ?? '',
          matchId: data['matchId'] ?? '',
          homeTeamId: data['homeTeamId'] ?? '',
          homeTeamName: data['homeTeamName'] ?? '',
          awayTeamId: data['awayTeamId'] ?? '',
          awayTeamName: data['awayTeamName'] ?? '',
          predictedResult: data['predictedResult'] ?? '',
          predictedHomeScore: data['predictedHomeScore'],
          predictedAwayScore: data['predictedAwayScore'],
          matchKickoff: data['matchKickoff'] != null ? _parseDateTime(data['matchKickoff']) : DateTime.now(),
          createdAt: _parseDateTime(data['createdAt']),
          updatedAt: data['updatedAt'] != null ? _parseDateTime(data['updatedAt']) : null,
          isCorrect: data['isCorrect'] ?? false,
          pointsAwarded: data['pointsAwarded'] ?? 0,
          actualResult: data['actualResult'],
          actualHomeScore: data['actualHomeScore'],
          actualAwayScore: data['actualAwayScore'],
        );
      }).toList();

      print('[PredictionDashboardService] Found ${predictions.length} weekly predictions');
      
      if (predictions.isEmpty) {
        print('[WARNING] PredictionDashboardService: No weekly predictions found for user $userId');
      }
      
      // Sort by creation date (newest first) - manual sorting since we removed orderBy
      predictions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      
      return predictions;
    } catch (e) {
      print('[PredictionDashboardService] Error loading weekly predictions: $e');
      return [];
    }
  }

  /// Get upcoming matches for predictions (not used - matches come from backend API)
  Future<List<Map<String, dynamic>>> getUpcomingMatchesForPrediction() async {
    // This method is not used in the dashboard anymore
    // Upcoming matches are provided by PredictionController from backend API
    print('[PredictionDashboardService] getUpcomingMatchesForPrediction called but not used');
    return [];
  }

  /// Get prediction statistics for current user
  Future<PredictionStats> getPredictionStats() async {
    try {
      final userId = _currentUserId;
      if (userId == null) {
        print('[PredictionDashboardService] No authenticated user');
        return PredictionStats(
        userId: '',
        leagueId: '',
        totalSeasonPredictions: 0,
        correctSeasonPredictions: 0,
        totalWeeklyPredictions: 0,
        correctWeeklyPredictions: 0,
        totalPointsEarned: 0,
        accuracyPercentage: 0.0,
      );
      }

      print('[PredictionDashboardService] Calculating prediction stats for user: $userId');

      // Get season prediction count
      final seasonSnapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.seasonWinnerPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      // Get weekly predictions
      final weeklySnapshot = await _firestoreService.firestore
          .collection(FirestoreCollections.weeklyMatchPredictions)
          .where('userId', isEqualTo: userId)
          .get();

      // Calculate statistics
      int totalSeasonPredictions = seasonSnapshot.docs.length;
      int totalWeeklyPredictions = weeklySnapshot.docs.length;
      int correctSeasonPredictions = 0;
      int correctWeeklyPredictions = 0;
      int totalPointsEarned = 0;

      // Process season predictions
      for (final doc in seasonSnapshot.docs) {
        final data = doc.data();
        if (data['isCorrect'] == true) {
          correctSeasonPredictions++;
        }
        totalPointsEarned += (data['pointsAwarded'] ?? 0) as int;
      }

      // Process weekly predictions
      for (final doc in weeklySnapshot.docs) {
        final data = doc.data();
        if (data['isCorrect'] == true) {
          correctWeeklyPredictions++;
        }
        totalPointsEarned += (data['pointsAwarded'] ?? 0) as int;
      }

      // Calculate accuracy percentage
      final totalPredictions = totalSeasonPredictions + totalWeeklyPredictions;
      final correctPredictions = correctSeasonPredictions + correctWeeklyPredictions;
      final accuracyPercentage = totalPredictions > 0 ? (correctPredictions / totalPredictions) * 100 : 0.0;

      final stats = PredictionStats(
        userId: userId,
        leagueId: 'premier_league', // Default league ID
        totalSeasonPredictions: totalSeasonPredictions,
        correctSeasonPredictions: correctSeasonPredictions,
        totalWeeklyPredictions: totalWeeklyPredictions,
        correctWeeklyPredictions: correctWeeklyPredictions,
        totalPointsEarned: totalPointsEarned,
        accuracyPercentage: accuracyPercentage,
      );

      print('[PredictionDashboardService] Calculated stats: $totalPredictions total, $correctPredictions correct, ${accuracyPercentage.toStringAsFixed(1)}% accuracy, $totalPointsEarned points');
      return stats;
    } catch (e) {
      print('[PredictionDashboardService] Error calculating prediction stats: $e');
      return PredictionStats(
        userId: '',
        leagueId: '',
        totalSeasonPredictions: 0,
        correctSeasonPredictions: 0,
        totalWeeklyPredictions: 0,
        correctWeeklyPredictions: 0,
        totalPointsEarned: 0,
        accuracyPercentage: 0.0,
      );
    }
  }

  /// Get unpredicted upcoming matches for current user
  List<Map<String, dynamic>> getUnpredictedUpcomingMatches() {
    // This would typically compare upcoming matches with existing predictions
    // For now, return empty list as we need match data structure
    return [];
  }

  /// Parse Firestore timestamp to DateTime
  DateTime _parseDateTime(dynamic timestamp) {
    if (timestamp == null) {
      print('[WARNING] PredictionDashboardService._parseDateTime: timestamp is null, using current time');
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
    
    // Handle DateTime objects
    if (timestamp is DateTime) {
      return timestamp;
    }
    
    // Handle ISO8601 strings (from prediction models)
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp);
      } catch (e) {
        print('[WARNING] PredictionDashboardService._parseDateTime: Failed to parse ISO8601 string "$timestamp": $e');
      }
    }
    
    print('[WARNING] PredictionDashboardService._parseDateTime: Unknown timestamp format, using current time. Type: ${timestamp.runtimeType}, Value: $timestamp');
    return DateTime.now();
  }
}
