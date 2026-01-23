import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/points_analysis_model.dart' as analysis;
import '../models/user_model.dart';
import '../models/points_transaction_model.dart';
import '../models/user_team_model.dart';
import '../models/unified_points_model.dart';
import '../constants/firestore_collections.dart';
import 'unified_points_service.dart';
import 'gameweek_firestore_service.dart';

/// Comprehensive service for points analysis with Firebase integration
/// Combines business logic and data access in one service
class PointsAnalysisService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Unified points service for new data source
  UnifiedPointsService? _unifiedPointsService;
  
  // Gameweek service for current gameweek detection
  GameweekFirestoreService? _gameweekService;

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;
  
  /// Get current gameweek from GameweekFirestoreService
  Future<int> getCurrentGameweek() async {
    try {
      if (_gameweekService != null) {
        final gameweek = await _gameweekService!.loadCurrentGameweek();
        debugPrint('[INFO] PointsAnalysisService: Current gameweek: $gameweek');
        return gameweek;
      } else {
        debugPrint('[WARNING] PointsAnalysisService: GameweekFirestoreService not available');
        return 7; // Safe fallback
      }
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get current gameweek: $e');
      return 7; // Safe fallback
    }
  }

  @override
  void onInit() {
    super.onInit();
    // Initialize unified points service if available
    try {
      _unifiedPointsService = Get.find<UnifiedPointsService>();
      debugPrint('[INFO] PointsAnalysisService: UnifiedPointsService found');
    } catch (e) {
      debugPrint('[INFO] PointsAnalysisService: UnifiedPointsService not available yet');
    }
    
    // Initialize gameweek service if available
    try {
      _gameweekService = Get.find<GameweekFirestoreService>();
      debugPrint('[INFO] PointsAnalysisService: GameweekFirestoreService found');
    } catch (e) {
      debugPrint('[INFO] PointsAnalysisService: GameweekFirestoreService not available yet');
    }
  }
  /// Calculate weekly average points
  static double calculateWeeklyAverage(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) return 0.0;
    final totalPoints = performance.fold(0, (sum, week) => sum + week.points);
    return totalPoints / performance.length;
  }
  
  /// Get best week points
  static int getBestWeekPoints(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) return 0;
    return performance.map((w) => w.points).reduce((a, b) => a > b ? a : b);
  }
  
  /// Get worst week points
  static int getWorstWeekPoints(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) return 0;
    return performance.map((w) => w.points).reduce((a, b) => a < b ? a : b);
  }
  
  /// Calculate performance statistics
  static Map<String, dynamic> calculatePerformanceStats(List<analysis.WeeklyPerformance> performance) {
    if (performance.isEmpty) {
      return {
        'totalWeeks': 0,
        'averagePoints': 0.0,
        'bestWeek': 0,
        'worstWeek': 0,
      };
    }
    
    final totalWeeks = performance.length;
    final totalPoints = performance.fold(0, (sum, week) => sum + week.points);
    final averagePoints = totalPoints / totalWeeks;
    final bestWeek = getBestWeekPoints(performance);
    final worstWeek = getWorstWeekPoints(performance);
    
    return {
      'totalWeeks': totalWeeks,
      'averagePoints': averagePoints,
      'bestWeek': bestWeek,
      'worstWeek': worstWeek,
    };
  }
  
  /// Format date for display
  static String formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
  
  /// Get transaction color based on type
  static String getTransactionColor(analysis.TransactionType type) {
    switch (type) {
      case analysis.TransactionType.signup:
        return 'green';
      case analysis.TransactionType.draft:
        return 'blue';
      case analysis.TransactionType.referral:
        return 'purple';
      case analysis.TransactionType.prediction:
        return 'orange';
      case analysis.TransactionType.teamPerformance:
        return 'teal';
      case analysis.TransactionType.other:
        return 'grey';
    }
  }
  
  /// Get transaction icon based on type
  static String getTransactionIcon(analysis.TransactionType type) {
    switch (type) {
      case analysis.TransactionType.signup:
        return 'person_add';
      case analysis.TransactionType.draft:
        return 'sports_soccer';
      case analysis.TransactionType.referral:
        return 'share';
      case analysis.TransactionType.prediction:
        return 'psychology';
      case analysis.TransactionType.teamPerformance:
        return 'trending_up';
      case analysis.TransactionType.other:
        return 'more_horiz';
    }
  }

  // ==================== UNIFIED POINTS SYSTEM METHODS ====================

  /// Get comprehensive points analysis using unified points system
  Future<analysis.PointsAnalysisModel?> getUnifiedPointsAnalysis() async {
    try {
      if (_unifiedPointsService == null) {
        debugPrint('[WARNING] PointsAnalysisService: UnifiedPointsService not available');
        return null;
      }

      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] PointsAnalysisService: No authenticated user');
        return null;
      }

      debugPrint('[INFO] PointsAnalysisService: Getting unified points analysis for: $userId');

      final unifiedUserPoints = _unifiedPointsService!.currentUserPoints.value;
      if (unifiedUserPoints == null) {
        debugPrint('[WARNING] PointsAnalysisService: No unified points data available');
        return null;
      }

      // Convert unified points to analysis model
      final analysisModel = await _convertToPointsAnalysisModel(unifiedUserPoints);
      debugPrint('[SUCCESS] PointsAnalysisService: Unified points analysis retrieved successfully');
      
      return analysisModel;
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get unified points analysis: $e');
      return null;
    }
  }

  /// Convert UnifiedUserPoints to PointsAnalysisModel
  Future<analysis.PointsAnalysisModel> _convertToPointsAnalysisModel(UnifiedUserPoints userPoints) async {
    // Get current gameweek to filter data
    int currentGameweek = 1;
    try {
      if (_gameweekService != null) {
        currentGameweek = await _gameweekService!.loadCurrentGameweek();
        debugPrint('[INFO] PointsAnalysisService: Current gameweek: $currentGameweek');
      } else {
        debugPrint('[WARNING] PointsAnalysisService: GameweekFirestoreService not available, using fallback');
      }
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get current gameweek: $e');
      currentGameweek = 7; // Safe fallback
    }
    
    // Create weekly performance data from gameweek breakdown (only up to current gameweek)
    final weeklyPerformance = <analysis.WeeklyPerformance>[];
    for (final entry in userPoints.gameweekBreakdown.entries) {
      final gameweek = int.tryParse(entry.key) ?? 0;
      final gameweekData = entry.value;
      
      // Only include data up to current gameweek
      if (gameweek <= currentGameweek && gameweek > 0) {
        weeklyPerformance.add(analysis.WeeklyPerformance(
          gameweek: gameweek,
          points: gameweekData.points,
          rank: gameweekData.rank ?? 0,
          averagePoints: 0.0, // Will be calculated separately if needed
          totalUsers: 0, // Will be calculated separately if needed
        ));
      }
    }

    // Sort by gameweek
    weeklyPerformance.sort((a, b) => a.gameweek.compareTo(b.gameweek));
    
    debugPrint('[INFO] PointsAnalysisService: Filtered weekly performance data: ${weeklyPerformance.length} weeks (up to gameweek $currentGameweek)');

    // Create transaction history from unified transactions
    final transactions = <analysis.PointsTransaction>[];
    int runningTotal = 0;
    for (final transaction in _unifiedPointsService!.userTransactions) {
      runningTotal += transaction.points;
      transactions.add(analysis.PointsTransaction(
        id: transaction.id,
        date: transaction.createdAt,
        type: _convertTransactionType(transaction.source),
        points: transaction.points,
        description: transaction.metadata['description'] ?? 'Points transaction',
        runningTotal: runningTotal,
        metadata: transaction.metadata,
      ));
    }

    // Get comprehensive ranking data from unified points system
    final rankingData = await _getUnifiedRankingData(userPoints);

    // Calculate comparison data with real values
    final comparison = analysis.PointsComparison(
      userRank: userPoints.rank,
      totalUsers: rankingData['totalUsers'],
      percentile: userPoints.percentile,
      pointsAboveAverage: rankingData['pointsAboveAverage'],
      pointsBelowLeader: rankingData['pointsBelowLeader'],
    );

    return analysis.PointsAnalysisModel(
      totalPoints: userPoints.totalPoints,
      breakdown: analysis.PointsBreakdown(
        teamPoints: userPoints.breakdown.teamPerformance,
        signupBonus: userPoints.breakdown.signupBonus,
        draftBonus: userPoints.breakdown.draftBonus,
        referralPoints: userPoints.breakdown.referralPoints,
        predictionPoints: userPoints.breakdown.predictionPoints,
        otherPoints: 0,
      ),
      transactions: transactions,
      weeklyPerformance: weeklyPerformance,
      comparison: comparison,
    );
  }

  /// Get comprehensive ranking data from unified points system
  Future<Map<String, dynamic>> _getUnifiedRankingData(UnifiedUserPoints userPoints) async {
    try {
      debugPrint('[INFO] PointsAnalysisService: Getting unified ranking data for user: ${userPoints.userId}');

      // Get all users from userPoints collection sorted by totalPoints
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .orderBy('totalPoints', descending: true)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] PointsAnalysisService: No users found in unified points for ranking');
        return {
          'totalUsers': 1,
          'pointsAboveAverage': 0,
          'pointsBelowLeader': 0,
        };
      }

      final users = snapshot.docs.map((doc) => doc.data()).toList();
      final totalUsers = users.length;

      debugPrint('[INFO] PointsAnalysisService: Found $totalUsers users in unified points system');

      // Calculate total points and find leader
      final totalPoints = users.fold<int>(0, (sum, user) => sum + ((user['totalPoints'] ?? 0) as int));
      final averagePoints = totalUsers > 0 ? totalPoints / totalUsers : 0;
      final leaderPoints = users.isNotEmpty ? users[0]['totalPoints'] ?? 0 : 0;

      final userTotalPoints = userPoints.totalPoints;
      final pointsAboveAverage = (userTotalPoints - averagePoints).round();
      final pointsBelowLeader = leaderPoints - userTotalPoints;

      debugPrint('[INFO] PointsAnalysisService: Ranking calculation - User: $userTotalPoints, Average: $averagePoints, Leader: $leaderPoints');
      debugPrint('[INFO] PointsAnalysisService: Points above average: $pointsAboveAverage, Points below leader: $pointsBelowLeader');

      return {
        'totalUsers': totalUsers,
        'pointsAboveAverage': pointsAboveAverage,
        'pointsBelowLeader': pointsBelowLeader,
      };

    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get unified ranking data: $e');
      return {
        'totalUsers': 1,
        'pointsAboveAverage': 0,
        'pointsBelowLeader': 0,
      };
    }
  }

  /// Convert unified transaction source to analysis transaction type
  analysis.TransactionType _convertTransactionType(String source) {
    switch (source) {
      case 'signupBonus':
        return analysis.TransactionType.signup;
      case 'draftBonus':
        return analysis.TransactionType.draft;
      case 'referralPoints':
        return analysis.TransactionType.referral;
      case 'predictionPoints':
        return analysis.TransactionType.prediction;
      case 'teamPerformance':
        return analysis.TransactionType.teamPerformance;
      default:
        return analysis.TransactionType.other;
    }
  }

  /// Get real-time unified points data (observable)
  Stream<analysis.PointsAnalysisModel?> getUnifiedPointsAnalysisStream() {
    if (_unifiedPointsService == null) {
      debugPrint('[WARNING] PointsAnalysisService: UnifiedPointsService not available');
      return Stream.value(null);
    }

    return _unifiedPointsService!.currentUserPoints.stream.asyncMap((unifiedUserPoints) async {
      if (unifiedUserPoints == null) return null;
      return await _convertToPointsAnalysisModel(unifiedUserPoints);
    });
  }
  
  /// Get filtered weekly performance data up to current gameweek
  Future<List<analysis.WeeklyPerformance>> getFilteredWeeklyPerformance(UnifiedUserPoints userPoints) async {
    final currentGameweek = await getCurrentGameweek();
    final weeklyPerformance = <analysis.WeeklyPerformance>[];
    
    for (final entry in userPoints.gameweekBreakdown.entries) {
      final gameweek = int.tryParse(entry.key) ?? 0;
      final gameweekData = entry.value;
      
      // Only include data up to current gameweek
      if (gameweek <= currentGameweek && gameweek > 0) {
        weeklyPerformance.add(analysis.WeeklyPerformance(
          gameweek: gameweek,
          points: gameweekData.points,
          rank: gameweekData.rank ?? 0,
          averagePoints: 0.0,
          totalUsers: 0,
        ));
      }
    }
    
    // Sort by gameweek
    weeklyPerformance.sort((a, b) => a.gameweek.compareTo(b.gameweek));
    
    debugPrint('[INFO] PointsAnalysisService: Filtered ${weeklyPerformance.length} weeks up to gameweek $currentGameweek');
    return weeklyPerformance;
  }

  // ==================== LEGACY FIREBASE DATA ACCESS METHODS ====================

  /// Get comprehensive user data including all point sources (LEGACY)
  Future<UserModel?> getUserData() async {
    try {
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] PointsAnalysisService: No authenticated user for user data');
        return null;
      }

      debugPrint('[INFO] PointsAnalysisService: Fetching user data for: $userId');

      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        debugPrint('[WARNING] PointsAnalysisService: User document does not exist');
        return null;
      }

      final userData = doc.data()!;
      debugPrint('[INFO] PointsAnalysisService: User data retrieved: $userData');
      debugPrint('[INFO] PointsAnalysisService: Raw signupBonus: ${userData['signupBonus']}, Raw draftBonus: ${userData['draftBonus']}');
      
      final userModel = UserModel.fromMap(userData);
      debugPrint('[INFO] PointsAnalysisService: UserModel created - TotalPoints: ${userModel.totalPoints}, SignupBonus: ${userModel.signupBonus}, DraftBonus: ${userModel.draftBonus}');
      
      return userModel;
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to fetch user data - $e');
      return null;
    }
  }

  /// Get all points transactions for the user
  Future<List<PointsTransactionModel>> getPointsTransactions() async {
    try {
      final userId = currentUserId;
      if (userId == null) return [];

      final snapshot = await _firestore
          .collection(FirestoreCollections.pointsTransactions)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => PointsTransactionModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to fetch points transactions - $e');
      return [];
    }
  }

  /// Get user's fantasy teams
  Future<List<UserTeam>> getUserTeams() async {
    try {
      final userId = currentUserId;
      if (userId == null) return [];

      final snapshot = await _firestore
          .collection(FirestoreCollections.userTeams)
          .where('userId', isEqualTo: userId)
          .get();

      return snapshot.docs
          .map((doc) => UserTeam.fromJson(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to fetch user teams - $e');
      return [];
    }
  }

  /// Get team performance points from team scores collection
  Future<int> getTeamPerformancePoints() async {
    try {
      final userId = currentUserId;
      if (userId == null) {
        debugPrint('[WARNING] PointsAnalysisService: No authenticated user for team performance');
        return 0;
      }

      debugPrint('[INFO] PointsAnalysisService: Fetching team scores for user: $userId');

      // Get team scores for the user from teamScores collection
      final snapshot = await _firestore
          .collection(FirestoreCollections.teamScores)
          .where('userId', isEqualTo: userId)
          .where('season', isEqualTo: '2025-26')
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] PointsAnalysisService: No team scores found for user');
        return 0;
      }

      debugPrint('[INFO] PointsAnalysisService: Found ${snapshot.docs.length} team score records');

      // Sum up all team scores
      int totalPoints = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final gameweekPoints = (data['totalScore'] ?? data['points'] ?? data['score'] ?? data['teamScore'] ?? 0) as int;
        totalPoints += gameweekPoints;
        
        debugPrint('[INFO] PointsAnalysisService: Gameweek ${data['gameweek'] ?? 'unknown'}: $gameweekPoints points');
      }

      debugPrint('[INFO] PointsAnalysisService: Total team performance points: $totalPoints');
      return totalPoints;
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to calculate team performance points - $e');
      return 0;
    }
  }

  /// Get referral points from referral transactions
  Future<int> getReferralPoints() async {
    try {
      final userId = currentUserId;
      if (userId == null) return 0;

      final snapshot = await _firestore
          .collection(FirestoreCollections.referrals)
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
      debugPrint('[ERROR] PointsAnalysisService: Failed to fetch referral points - $e');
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
      debugPrint('[ERROR] PointsAnalysisService: Failed to fetch prediction points - $e');
      return 0;
    }
  }

  /// Get comprehensive points breakdown
  Future<Map<String, int>> getPointsBreakdown() async {
    try {
      debugPrint('[INFO] PointsAnalysisService: Starting points breakdown calculation...');
      
      final userData = await getUserData();
      if (userData == null) {
        debugPrint('[WARNING] PointsAnalysisService: No user data available for breakdown');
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

      debugPrint('[INFO] PointsAnalysisService: User data available - TotalPoints: ${userData.totalPoints}, SignupBonus: ${userData.signupBonus}, DraftBonus: ${userData.draftBonus}');

      // Get team performance points
      final teamPoints = await getTeamPerformancePoints();
      debugPrint('[INFO] PointsAnalysisService: Team points calculated: $teamPoints');
      
      // Get referral points
      final referralPoints = await getReferralPoints();
      debugPrint('[INFO] PointsAnalysisService: Referral points calculated: $referralPoints');
      
      // Get prediction points
      final predictionPoints = await getPredictionPoints();
      debugPrint('[INFO] PointsAnalysisService: Prediction points calculated: $predictionPoints');

      // Calculate the real total points from all sources
      final calculatedTotalPoints = teamPoints + userData.signupBonus + userData.draftBonus + referralPoints + predictionPoints;
      
      debugPrint('[INFO] PointsAnalysisService: Points calculation - Stored total: ${userData.totalPoints}, Calculated total: $calculatedTotalPoints');
      debugPrint('[INFO] PointsAnalysisService: Breakdown - Team: $teamPoints, Signup: ${userData.signupBonus}, Draft: ${userData.draftBonus}, Referral: $referralPoints, Prediction: $predictionPoints');
      
      final breakdown = {
        'totalPoints': calculatedTotalPoints, // Use calculated total instead of stored total
        'teamPoints': teamPoints,
        'signupBonus': userData.signupBonus,
        'draftBonus': userData.draftBonus,
        'referralPoints': referralPoints,
        'predictionPoints': predictionPoints,
        'otherPoints': 0, // No other points since we're calculating from all known sources
      };

      debugPrint('[INFO] PointsAnalysisService: Final breakdown: $breakdown');
      return breakdown;
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get points breakdown - $e');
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
        debugPrint('[WARNING] PointsAnalysisService: No authenticated user for ranking');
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
          .collection(FirestoreCollections.users)
          .orderBy('totalPoints', descending: true)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] PointsAnalysisService: No users found for ranking');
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
        debugPrint('[WARNING] PointsAnalysisService: Current user not found in ranking');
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
      debugPrint('[ERROR] PointsAnalysisService: Failed to get user ranking - $e');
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
      if (userId == null) {
        debugPrint('[WARNING] PointsAnalysisService: No authenticated user for weekly performance');
        return [];
      }

      debugPrint('[INFO] PointsAnalysisService: Fetching weekly performance for user: $userId');

      // Get team scores for the user from teamScores collection
      final snapshot = await _firestore
          .collection(FirestoreCollections.teamScores)
          .where('userId', isEqualTo: userId)
          .where('season', isEqualTo: '2025-26')
          .orderBy('gameweek', descending: false)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('[WARNING] PointsAnalysisService: No team scores found for weekly performance');
        return [];
      }

      debugPrint('[INFO] PointsAnalysisService: Found ${snapshot.docs.length} team score records for weekly performance');

      // Convert team scores to weekly performance data
      List<Map<String, dynamic>> weeklyPerformance = [];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final gameweek = data['gameweek'] ?? 0;
        final points = (data['totalScore'] ?? data['points'] ?? data['score'] ?? data['teamScore'] ?? 0) as int;
        
        debugPrint('[INFO] PointsAnalysisService: Processing gameweek $gameweek with $points points');
        debugPrint('[DEBUG] PointsAnalysisService: Raw data: $data');
        
        weeklyPerformance.add({
          'gameweek': gameweek,
          'points': points,
          'rank': 0, // Will be calculated separately if needed
          'averagePoints': 0.0, // Will be calculated separately if needed
          'totalUsers': 0, // Will be calculated separately if needed
        });
      }

      debugPrint('[SUCCESS] PointsAnalysisService: Weekly performance data prepared: ${weeklyPerformance.length} gameweeks');
      debugPrint('[DEBUG] PointsAnalysisService: Final weekly performance data: $weeklyPerformance');
      return weeklyPerformance;
    } catch (e) {
      debugPrint('[ERROR] PointsAnalysisService: Failed to get weekly performance - $e');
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
      debugPrint('[ERROR] PointsAnalysisService: Failed to update user total points - $e');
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
      debugPrint('[ERROR] PointsAnalysisService: Failed to add points transaction - $e');
    }
  }

  /// Listen to user data changes
  Stream<UserModel?> listenToUserData() {
    final userId = currentUserId;
    if (userId == null) {
      return Stream.value(null);
    }

    return _firestore
        .collection(FirestoreCollections.users)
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
        .collection(FirestoreCollections.pointsTransactions)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PointsTransactionModel.fromMap(doc.data()))
            .toList());
  }
}
