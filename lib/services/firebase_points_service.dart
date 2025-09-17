import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/user_model.dart';
import '../models/points_transaction_model.dart';
import '../models/user_team_model.dart';

/// Comprehensive Firebase service for points analysis
/// Provides direct access to Firebase data for accurate point calculations
class FirebasePointsService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  /// Get comprehensive user data including all point sources
  Future<UserModel?> getUserData() async {
    try {
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] FirebasePointsService: No authenticated user for user data');
        return null;
      }

      debugPrint('[INFO] FirebasePointsService: Fetching user data for: $userId');

      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        debugPrint('[WARNING] FirebasePointsService: User document does not exist');
        return null;
      }

      final userData = doc.data()!;
      debugPrint('[INFO] FirebasePointsService: User data retrieved: $userData');
      debugPrint('[INFO] FirebasePointsService: Raw signupBonus: ${userData['signupBonus']}, Raw draftBonus: ${userData['draftBonus']}');
      
      final userModel = UserModel.fromMap(userData);
      debugPrint('[INFO] FirebasePointsService: UserModel created - TotalPoints: ${userModel.totalPoints}, SignupBonus: ${userModel.signupBonus}, DraftBonus: ${userModel.draftBonus}');
      
      return userModel;
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to fetch user data - $e');
      return null;
    }
  }

  /// Get all points transactions for the user
  Future<List<PointsTransactionModel>> getPointsTransactions() async {
    try {
      final userId = currentUserId;
      if (userId == null) return [];

      final snapshot = await _firestore
          .collection('pointsTransactions')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => PointsTransactionModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to fetch points transactions - $e');
      return [];
    }
  }

  /// Get user's fantasy teams
  Future<List<UserTeam>> getUserTeams() async {
    try {
      final userId = currentUserId;
      if (userId == null) return [];

      final snapshot = await _firestore
          .collection('userTeams')
          .where('userId', isEqualTo: userId)
          .get();

      return snapshot.docs
          .map((doc) => UserTeam.fromJson(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to fetch user teams - $e');
      return [];
    }
  }

  /// Get team performance points from team scores collection
  Future<int> getTeamPerformancePoints() async {
    try {
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] FirebasePointsService: No authenticated user for team performance');
        return 0;
      }

      debugPrint('[INFO] FirebasePointsService: Fetching team scores for user: $userId');

      // Get team scores for the user from teamscores collection
      final snapshot = await _firestore
          .collection('teamScores')
          .where('userId', isEqualTo: userId)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] FirebasePointsService: No team scores found for user');
        return 0;
      }

      debugPrint('[INFO] FirebasePointsService: Found ${snapshot.docs.length} team score records');

      // Sum up all team scores
      int totalPoints = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final gameweekPoints = (data['totalScore'] ?? data['points'] ?? data['score'] ?? data['teamScore'] ?? 0) as int;
        totalPoints += gameweekPoints;
        
        debugPrint('[INFO] FirebasePointsService: Gameweek ${data['gameweek'] ?? 'unknown'}: $gameweekPoints points');
      }

      debugPrint('[INFO] FirebasePointsService: Total team performance points: $totalPoints');
      return totalPoints;
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to calculate team performance points - $e');
      return 0;
    }
  }

  /// Get referral points from referral transactions
  Future<int> getReferralPoints() async {
    try {
      final userId = currentUserId;
      if (userId == null) return 0;

      final snapshot = await _firestore
          .collection('referrals')
          .where('referrerId', isEqualTo: userId)
          .where('status', isEqualTo: 'completed')
          .get();

      int totalPoints = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        totalPoints += (data['pointsAwarded'] ?? 0) as int;
      }

      return totalPoints;
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to fetch referral points - $e');
      return 0;
    }
  }

  /// Get prediction points (if prediction system is implemented)
  Future<int> getPredictionPoints() async {
    try {
      final userId = currentUserId;
      if (userId == null) return 0;

      // This would depend on your prediction system implementation
      // For now, return 0 as prediction system may not be fully implemented
      return 0;
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to fetch prediction points - $e');
      return 0;
    }
  }

  /// Get comprehensive points breakdown
  Future<Map<String, int>> getPointsBreakdown() async {
    try {
      debugPrint('[INFO] FirebasePointsService: Starting points breakdown calculation...');
      
      final userData = await getUserData();
      if (userData == null) {
        debugPrint('[WARNING] FirebasePointsService: No user data available for breakdown');
        return {
          'totalPoints': 0,
          'teamPoints': 0,
          'signupBonus': 0,
          'draftBonus': 0,
          'referralPoints': 0,
          'predictionPoints': 0,
          'otherPoints': 0,
        };
      }

      debugPrint('[INFO] FirebasePointsService: User data available - TotalPoints: ${userData.totalPoints}, SignupBonus: ${userData.signupBonus}, DraftBonus: ${userData.draftBonus}');

      // Get team performance points
      final teamPoints = await getTeamPerformancePoints();
      debugPrint('[INFO] FirebasePointsService: Team points calculated: $teamPoints');
      
      // Get referral points
      final referralPoints = await getReferralPoints();
      debugPrint('[INFO] FirebasePointsService: Referral points calculated: $referralPoints');
      
      // Get prediction points
      final predictionPoints = await getPredictionPoints();
      debugPrint('[INFO] FirebasePointsService: Prediction points calculated: $predictionPoints');

      // Calculate the real total points from all sources
      final calculatedTotalPoints = teamPoints + userData.signupBonus + userData.draftBonus + referralPoints + predictionPoints;
      
      debugPrint('[INFO] FirebasePointsService: Points calculation - Stored total: ${userData.totalPoints}, Calculated total: $calculatedTotalPoints');
      debugPrint('[INFO] FirebasePointsService: Breakdown - Team: $teamPoints, Signup: ${userData.signupBonus}, Draft: ${userData.draftBonus}, Referral: $referralPoints, Prediction: $predictionPoints');
      
      final breakdown = {
        'totalPoints': calculatedTotalPoints, // Use calculated total instead of stored total
        'teamPoints': teamPoints,
        'signupBonus': userData.signupBonus,
        'draftBonus': userData.draftBonus,
        'referralPoints': referralPoints,
        'predictionPoints': predictionPoints,
        'otherPoints': 0, // No other points since we're calculating from all known sources
      };

      debugPrint('[INFO] FirebasePointsService: Final breakdown: $breakdown');
      return breakdown;
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to get points breakdown - $e');
      return {
        'totalPoints': 0,
        'teamPoints': 0,
        'signupBonus': 0,
        'draftBonus': 0,
        'referralPoints': 0,
        'predictionPoints': 0,
        'otherPoints': 0,
      };
    }
  }

  /// Get user ranking data
  Future<Map<String, dynamic>> getUserRanking() async {
    try {
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] FirebasePointsService: No authenticated user for ranking');
        return {
          'userRank': 1,
          'totalUsers': 1,
          'percentile': 100.0,
          'pointsAboveAverage': 0,
          'pointsBelowLeader': 0,
        };
      }

      // Get all users sorted by total points
      final snapshot = await _firestore
          .collection('users')
          .orderBy('totalPoints', descending: true)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] FirebasePointsService: No users found for ranking');
        return {
          'userRank': 1,
          'totalUsers': 1,
          'percentile': 100.0,
          'pointsAboveAverage': 0,
          'pointsBelowLeader': 0,
        };
      }

      final users = snapshot.docs.map((doc) => doc.data()).toList();
      final totalUsers = users.length;

      // Find current user's rank
      int userRank = 0;
      int userPoints = 0;
      for (int i = 0; i < users.length; i++) {
        if (users[i]['uid'] == userId) {
          userRank = i + 1;
          userPoints = users[i]['totalPoints'] ?? 0;
          break;
        }
      }

      if (userRank == 0) {
        debugPrint('[WARNING] FirebasePointsService: Current user not found in ranking');
        return {
          'userRank': 1,
          'totalUsers': totalUsers,
          'percentile': 100.0,
          'pointsAboveAverage': 0,
          'pointsBelowLeader': 0,
        };
      }

      // Calculate percentile
      final percentile = totalUsers > 0 ? ((totalUsers - userRank + 1) / totalUsers) * 100 : 0.0;

      // Calculate points above average and below leader
      final totalPoints = users.fold<int>(0, (sum, user) => sum + ((user['totalPoints'] ?? 0) as int));
      final averagePoints = totalUsers > 0 ? totalPoints / totalUsers : 0;
      final leaderPoints = users.isNotEmpty ? users[0]['totalPoints'] ?? 0 : 0;

      return {
        'userRank': userRank,
        'totalUsers': totalUsers,
        'percentile': percentile,
        'pointsAboveAverage': (userPoints - averagePoints).round(),
        'pointsBelowLeader': leaderPoints - userPoints,
      };
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to get user ranking - $e');
      return {
        'userRank': 1,
        'totalUsers': 1,
        'percentile': 100.0,
        'pointsAboveAverage': 0,
        'pointsBelowLeader': 0,
      };
    }
  }

  /// Get weekly performance data
  Future<List<Map<String, dynamic>>> getWeeklyPerformance() async {
    try {
      final userId = currentUserId;
      if (userId == null) return [];

      // This would require a more complex implementation
      // For now, return empty list as weekly performance tracking
      // would need to be implemented based on your gameweek system
      return [];
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to get weekly performance - $e');
      return [];
    }
  }

  /// Update user's total points in Firebase
  Future<void> updateUserTotalPoints(int newTotalPoints) async {
    try {
      final userId = currentUserId;
      if (userId == null) return;

      await _firestore.collection('users').doc(userId).update({
        'totalPoints': newTotalPoints,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to update user total points - $e');
    }
  }

  /// Add a new points transaction
  Future<void> addPointsTransaction({
    required String type,
    required int points,
    required String description,
    String? referralId,
  }) async {
    try {
      final userId = currentUserId;
      if (userId == null) return;

      final transactionId = _firestore.collection('pointsTransactions').doc().id;
      
      await _firestore.collection('pointsTransactions').doc(transactionId).set({
        'id': transactionId,
        'userId': userId,
        'type': type,
        'points': points,
        'referralId': referralId,
        'description': description,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Update user's total points
      final userData = await getUserData();
      if (userData != null) {
        await updateUserTotalPoints(userData.totalPoints + points);
      }
    } catch (e) {
      debugPrint('[ERROR] FirebasePointsService: Failed to add points transaction - $e');
    }
  }

  /// Listen to user data changes
  Stream<UserModel?> listenToUserData() {
    final userId = currentUserId;
    if (userId == null) {
      return Stream.value(null);
    }

    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists) return null;
          return UserModel.fromMap(snapshot.data()!);
        });
  }

  /// Listen to points transactions changes
  Stream<List<PointsTransactionModel>> listenToPointsTransactions() {
    final userId = currentUserId;
    if (userId == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('pointsTransactions')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PointsTransactionModel.fromMap(doc.data()))
            .toList());
  }
}
