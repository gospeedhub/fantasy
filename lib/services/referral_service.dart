import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/referral_model.dart';
import '../services/api_service.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';

/// Unified ReferralService that uses the unified ApiService and direct Firestore for reads
/// This maintains backward compatibility while using the new unified architecture
class ReferralService {
  static final ApiService _apiService = ApiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Register user with optional referral code
  Future<Map<String, dynamic>> registerUser({
    required String displayName,
    String? referralCode,
  }) async {
    return await _apiService.registerUser(
      displayName: displayName,
      referralCode: referralCode,
    );
  }

  // Use direct Firestore streams for real-time data

  /// Stream user document for basic referral stats (invite code, total referrals, level)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUserDoc(String userId) {
    return _firestore.collection('users').doc(userId).snapshots();
  }

  /// Stream referral hierarchy for network breakdown
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamHierarchyDoc(
    String userId,
  ) {
    return _firestore.collection('referralHierarchy').doc(userId).snapshots();
  }

  /// Fetch referral network entries stored in the scalable subcollection.
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> getNetworkEntries({
    required String userId,
    required int level,
    required int limit,
  }) async {
    return (await _firestore
            .collection('referralHierarchy')
            .doc(userId)
            .collection('network')
            .where('level', isEqualTo: level)
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .get())
        .docs;
  }

  /// Stream recent referrals
  Stream<List<ReferralModel>> streamRecentReferrals(String userId) {
    return _firestore
        .collection('referrals')
        .where('referrerId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final docs = snapshot.docs;
          // Client-side sort if needed, or rely on Firestore default
          // docs.sort((a, b) => ...); // Optional
          return docs.map((doc) => ReferralModel.fromMap(doc.data())).toList();
        });
  }

  /// Get referral statistics (Legacy fallback)
  Future<ReferralStatsModel?> getReferralStats(String userId) async {
    final data = await _apiService.getReferralStats(userId);
    return ReferralStatsModel.fromMap(data);
  }

  /// Get referral hierarchy
  Future<Map<String, dynamic>> getReferralHierarchy(String userId) async {
    return await _apiService.getReferralHierarchy(userId);
  }

  /// Validate referral code (public)
  Future<Map<String, dynamic>> validateReferralCodePublic(String code) async {
    return await _apiService.validateReferralCodePublic(code);
  }

  /// Validate referral code (authenticated)
  Future<Map<String, dynamic>> validateReferralCode(String code) async {
    return await _apiService.validateReferralCode(code);
  }

  /// Generate new invite code
  Future<Map<String, dynamic>> generateInviteCode() async {
    return await _apiService.generateInviteCode();
  }

  /// Get points transactions
  Future<List<PointsTransactionModel>> getPointsTransactions(
    String userId, {
    int? limit,
    int? offset,
  }) async {
    final data = await _apiService.getPointsTransactions(
      userId,
      limit: limit,
      offset: offset,
    );
    // The API returns a map with 'transactions' key containing the list
    final transactionsList = data['transactions'] as List<dynamic>? ?? [];
    return transactionsList
        .map((item) => PointsTransactionModel.fromMap(item))
        .toList();
  }

  /// Register with referral (alias for registerUser)
  Future<Map<String, dynamic>?> registerWithReferral({
    required String displayName,
    String? referralCode,
  }) async {
    try {
      return await _apiService.registerUser(
        displayName: displayName,
        referralCode: referralCode,
      );
    } catch (e) {
      return null;
    }
  }

  /// Validate invite code public (alias for validateReferralCodePublic)
  Future<Map<String, dynamic>> validateInviteCodePublic(String code) async {
    return await _apiService.validateReferralCodePublic(code);
  }

  /// Validate invite code (alias for validateReferralCode)
  Future<Map<String, dynamic>> validateInviteCode(String code) async {
    return await _apiService.validateReferralCode(code);
  }

  /// Generate new invite code (alias for generateInviteCode)
  Future<Map<String, dynamic>> generateNewInviteCode() async {
    return await _apiService.generateInviteCode();
  }

  /// Check if user is registered in referral system
  Future<bool> isUserRegisteredInReferralSystem(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      // Check if inviteCode exists, which implies registration in referral system
      return doc.exists && (doc.data()?['inviteCode'] != null);
    } catch (e) {
      return false;
    }
  }

  /// Recalculate all points for the user from source collections
  Future<void> recalculatePoints(String userId) async {
    try {
      await _apiService.recalculateUserPoints(userId);
    } catch (e) {
      print('[ERROR] ReferralService: Failed to recalculate points: $e');
    }
  }

  /// Clear all referral service data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] ReferralService: Clearing all referral service data...');
      // ReferralService doesn't store local state, so just log
      print('[SUCCESS] ReferralService: All referral service data cleared');
    } catch (e) {
      print('[ERROR] ReferralService: Error clearing data: $e');
    }
  }
}
