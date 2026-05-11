import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../models/knockout_match_model.dart';
import '../models/knockout_team_model.dart';
import '../models/user_bracket_prediction_model.dart';
import 'activity_tracking_service.dart';
import 'api_service.dart';

class KnockoutBracketService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get all knockout matches for the tournament
  Future<List<KnockoutMatch>> getKnockoutMatches() async {
    try {
      final snapshot = await _firestore
          .collection('knockout_stages')
          .doc('fifa_2026')
          .collection('matches')
          .orderBy('positionIndex')
          .get();

      return snapshot.docs
          .map((doc) => KnockoutMatch.fromJson({...doc.data(), 'id': doc.id}))
          .toList();
    } catch (e) {
      print('[ERROR] KnockoutBracketService: Failed to get matches: $e');
      return [];
    }
  }

  /// Stream of all knockout matches for real-time updates
  Stream<List<KnockoutMatch>> getKnockoutMatchesStream() {
    return _firestore
        .collection('knockout_stages')
        .doc('fifa_2026')
        .collection('matches')
        .orderBy('positionIndex')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => KnockoutMatch.fromJson({...doc.data(), 'id': doc.id}))
          .toList();
    });
  }
  
  /// Stream of all teams participating in the knockout stage
  Stream<List<KnockoutTeam>> getAllTeamsStream() {
    return _firestore
        .collection('knockout_stages')
        .doc('fifa_2026')
        .collection('teams')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => KnockoutTeam.fromJson({...doc.data(), 'id': doc.id}))
          .toList();
    });
  }

  /// Get user's bracket prediction
  Future<UserBracketPrediction?> getUserBracketPrediction() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore
          .collection('user_bracket_predictions')
          .doc(user.uid)
          .get();

      if (!doc.exists) return null;

      return UserBracketPrediction.fromJson(doc.data()!);
    } catch (e) {
      print('[ERROR] KnockoutBracketService: Failed to get user prediction: $e');
      return null;
    }
  }

  /// Save user's bracket prediction with API validation
  Future<void> saveUserBracketPrediction(UserBracketPrediction prediction) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final apiService = ApiService();
      final response = await apiService.post(
        '/api/predictions/bracket/save',
        body: prediction.toJson(),
      );

      if (!response.success) {
        throw Exception(response.message);
      }

      // Track engagement
      if (Get.isRegistered<ActivityTrackingService>()) {
        Get.find<ActivityTrackingService>().trackUserInteraction('save_bracket_prediction');
      }
    } catch (e) {
      print('[ERROR] KnockoutBracketService: Failed to save prediction via API: $e');
      rethrow;
    }
  }

  /// (Admin only) Update official match result
  Future<void> updateMatchResult(String matchId, String winnerId) async {
    try {
      await _firestore
          .collection('knockout_stages')
          .doc('fifa_2026')
          .collection('matches')
          .doc(matchId)
          .update({'winnerId': winnerId});
          
      // Logic to move winner to next match would ideally happen in a Cloud Function trigger,
      // but we can also handle it here for simpler direct updates if needed.
    } catch (e) {
      print('[ERROR] KnockoutBracketService: Failed to update match result: $e');
      rethrow;
    }
  }
}
