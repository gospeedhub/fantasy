import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';
import '../utils/network_config.dart';

class ReferralService extends GetxController {
  // Use NetworkConfig for dynamic backend URL
  String get baseUrl => NetworkConfig.backendUrl;
  
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get authentication headers
  Future<Map<String, String>> get _authHeaders async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');
    
    final token = await user.getIdToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Register user with optional referral code
  Future<Map<String, dynamic>?> registerWithReferral({
    required String displayName,
    String? referralCode,
  }) async {
    try {
      final headers = await _authHeaders;
      final body = {
        'displayName': displayName,
        if (referralCode != null && referralCode.isNotEmpty) 
          'referralCode': referralCode,
      };

      print('Sending registration request to backend with data: $body');

      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/register'),
        headers: headers,
        body: json.encode(body),
      );

      print('Backend response status: ${response.statusCode}');
      print('Backend response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final result = json.decode(response.body);
        print('Registration successful: $result');
        return result;
      } else {
        final error = json.decode(response.body);
        print('Registration failed with error: $error');
        throw Exception(error['error'] ?? 'Registration failed');
      }
    } catch (e) {
      print('Registration error: $e');
      if (e.toString().contains('User not authenticated')) {
        print('Authentication issue - user may need to re-authenticate');
      }
      Get.snackbar('Registration Error', e.toString());
      return null;
    }
  }

  // Get user's referral statistics
  Future<ReferralStatsModel?> getReferralStats(String userId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('$baseUrl/api/referral/stats/$userId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return ReferralStatsModel.fromMap(data);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to get referral stats');
      }
    } catch (e) {
      print('Get referral stats error: $e');
      Get.snackbar('Error', 'Failed to load referral statistics');
      return null;
    }
  }

  // Get user's referral network/hierarchy
  Future<Map<String, dynamic>?> getReferralHierarchy(String userId) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('$baseUrl/api/referral/hierarchy/$userId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to get referral hierarchy');
      }
    } catch (e) {
      print('Get referral hierarchy error: $e');
      Get.snackbar('Error', 'Failed to load referral network');
      return null;
    }
  }

  // Validate invite code (PUBLIC - no authentication required)
  Future<Map<String, dynamic>?> validateInviteCodePublic(String code) async {
    try {
      final body = {'code': code};

      final response = await http.post(
        Uri.parse('$baseUrl/api/referral/validate-code-public'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        return {
          'valid': false,
          'error': error['error'] ?? 'Invalid invite code'
        };
      }
    } catch (e) {
      print('Validate invite code error: $e');
      return {
        'valid': false,
        'error': 'Failed to validate invite code'
      };
    }
  }

  // Validate invite code (AUTHENTICATED - for additional security)
  Future<Map<String, dynamic>?> validateInviteCode(String code) async {
    try {
      final headers = await _authHeaders;
      final body = {'code': code};

      final response = await http.post(
        Uri.parse('$baseUrl/api/referral/validate-code'),
        headers: headers,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        return {
          'valid': false,
          'error': error['error'] ?? 'Invalid invite code'
        };
      }
    } catch (e) {
      print('Validate invite code error: $e');
      return {
        'valid': false,
        'error': 'Failed to validate invite code'
      };
    }
  }

  // Get user's points transaction history
  Future<List<PointsTransactionModel>> getPointsTransactions(
    String userId, {
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final headers = await _authHeaders;
      final response = await http.get(
        Uri.parse('$baseUrl/api/points/transactions/$userId?limit=$limit&offset=$offset'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final transactions = data['transactions'] as List<dynamic>;
        return transactions
            .map((item) => PointsTransactionModel.fromMap(item))
            .toList();
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to get points transactions');
      }
    } catch (e) {
      print('Get points transactions error: $e');
      Get.snackbar('Error', 'Failed to load points history');
      return [];
    }
  }

  // Generate new invite code
  Future<Map<String, dynamic>?> generateNewInviteCode() async {
    try {
      final headers = await _authHeaders;
      final response = await http.post(
        Uri.parse('$baseUrl/api/referral/generate-code'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Failed to generate invite code');
      }
    } catch (e) {
      print('Generate invite code error: $e');
      Get.snackbar('Error', 'Failed to generate new invite code');
      return null;
    }
  }

  // Helper method to check if user is registered in the referral system
  Future<bool> isUserRegisteredInReferralSystem() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final stats = await getReferralStats(user.uid);
      return stats != null;
    } catch (e) {
      return false;
    }
  }
}
