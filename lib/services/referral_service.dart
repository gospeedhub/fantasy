import '../services/api_service.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';

/// Unified ReferralService that uses the unified ApiService
/// This maintains backward compatibility while using the new unified architecture
class ReferralService {
  static final ApiService _apiService = ApiService();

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

  /// Get referral statistics
  Future<ReferralStatsModel?> getReferralStats(String userId) async {
    final data = await _apiService.getReferralStats(userId);
    return data != null ? ReferralStatsModel.fromMap(data) : null;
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
  Future<List<PointsTransactionModel>> getPointsTransactions(String userId, {int? limit, int? offset}) async {
    final data = await _apiService.getPointsTransactions(userId, limit: limit, offset: offset);
    // The API returns a map with 'transactions' key containing the list
    final transactionsList = data['transactions'] as List<dynamic>? ?? [];
    return transactionsList.map((item) => PointsTransactionModel.fromMap(item)).toList();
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
      final stats = await _apiService.getReferralStats(userId);
      return stats.isNotEmpty;
    } catch (e) {
      return false;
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
