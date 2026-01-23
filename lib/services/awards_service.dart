import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/award_model.dart';

/// Service for fetching awards for user-facing screens
/// Fetches directly from Firestore for better performance
class AwardsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get all active awards directly from Firestore
  Future<List<AwardModel>> getAwards({String? category}) async {
    try {
      Query query = _firestore
          .collection('awards')
          .where('isActive', isEqualTo: true);

      // Filter by category if provided
      if (category != null) {
        query = query.where('category', isEqualTo: category);
      }

      // Order by display order
      query = query.orderBy('displayOrder');

      final snapshot = await query.get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        // Remove the stored 'id' field to avoid overwriting the document ID
        final dataWithoutId = Map<String, dynamic>.from(data);
        dataWithoutId.remove('id');
        
        return AwardModel.fromJson({
          'id': doc.id, // Use the actual Firestore document ID
          ...dataWithoutId,
        });
      }).toList();
    } catch (e) {
      print('[ERROR] AwardsService: Error fetching awards from Firestore: $e');
      rethrow;
    }
  }

  /// Get weekly awards
  Future<List<AwardModel>> getWeeklyAwards() async {
    return getAwards(category: 'weekly');
  }

  /// Get season awards
  Future<List<AwardModel>> getSeasonAwards() async {
    return getAwards(category: 'season');
  }
}


