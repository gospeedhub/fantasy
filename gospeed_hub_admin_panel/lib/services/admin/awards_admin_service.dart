import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../models/admin/award_model.dart';
import '../../constants/firestore_collections.dart';

/// Service for award management operations
/// Handles CRUD operations for awards
/// All operations read/write directly from/to Firestore (matching backend logic)
class AwardsAdminService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get all awards
  /// Reads directly from Firestore, matching backend logic
  Future<List<AwardModel>> getAwards({String? category}) async {
    try {
      Query query = _firestore.collection(FirestoreCollections.awards);
      
      // Filter by category if provided (same as backend)
      if (category != null && category.isNotEmpty) {
        query = query.where('category', isEqualTo: category);
      }
      
      final snapshot = await query.get();
      
      final List<AwardModel> awards = [];
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        
        // Remove the stored 'id' field to avoid overwriting the document ID (same as backend)
        final dataWithoutId = Map<String, dynamic>.from(data);
        dataWithoutId.remove('id');
        
        // Convert Firestore Timestamps to DateTime (same as backend converts to ISO strings)
        final createdAt = data['createdAt'];
        final updatedAt = data['updatedAt'];
        
        DateTime? createdAtDate;
        if (createdAt != null) {
          if (createdAt is Timestamp) {
            createdAtDate = createdAt.toDate();
          } else if (createdAt is DateTime) {
            createdAtDate = createdAt;
          }
        }
        
        DateTime? updatedAtDate;
        if (updatedAt != null) {
          if (updatedAt is Timestamp) {
            updatedAtDate = updatedAt.toDate();
          } else if (updatedAt is DateTime) {
            updatedAtDate = updatedAt;
          }
        }
        
        // Use the actual Firestore document ID (same as backend)
        final awardData = <String, dynamic>{
          'awardId': doc.id,
          ...dataWithoutId,
          if (createdAtDate != null) 'createdAt': createdAtDate,
          if (updatedAtDate != null) 'updatedAt': updatedAtDate,
        };
        
        awards.add(AwardModel.fromJson(awardData));
      }
      
      return awards;
    } catch (e) {
      print('Error fetching awards: $e');
      rethrow;
    }
  }

  /// Get award by ID
  /// Reads directly from Firestore, matching backend logic
  Future<AwardModel> getAward(String awardId) async {
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.awards)
          .doc(awardId)
          .get();
      
      if (!doc.exists) {
        throw Exception('Award not found');
      }
      
      final data = doc.data();
      if (data == null) {
        throw Exception('Award data is null');
      }
      
      // Remove the stored 'id' field to avoid overwriting the document ID (same as backend)
      final dataWithoutId = Map<String, dynamic>.from(data);
      dataWithoutId.remove('id');
      
      // Convert Firestore Timestamps to DateTime (same as backend converts to ISO strings)
      final createdAt = data['createdAt'];
      final updatedAt = data['updatedAt'];
      
      DateTime? createdAtDate;
      if (createdAt != null) {
        if (createdAt is Timestamp) {
          createdAtDate = createdAt.toDate();
        } else if (createdAt is DateTime) {
          createdAtDate = createdAt;
        }
      }
      
      DateTime? updatedAtDate;
      if (updatedAt != null) {
        if (updatedAt is Timestamp) {
          updatedAtDate = updatedAt.toDate();
        } else if (updatedAt is DateTime) {
          updatedAtDate = updatedAt;
        }
      }
      
      // Use the actual Firestore document ID (same as backend)
      final awardData = <String, dynamic>{
        'awardId': doc.id,
        ...dataWithoutId,
        if (createdAtDate != null) 'createdAt': createdAtDate,
        if (updatedAtDate != null) 'updatedAt': updatedAtDate,
      };
      
      return AwardModel.fromJson(awardData);
    } catch (e) {
      print('Error fetching award: $e');
      rethrow;
    }
  }

  /// Create new award
  /// Writes directly to Firestore, matching backend logic
  Future<AwardModel> createAward(AwardModel award) async {
    try {
      // Get current user for updatedBy (same as backend)
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }
      
      // Validation (same as backend)
      if (award.name.isEmpty || award.description.isEmpty || 
          award.prize.isEmpty || award.category.isEmpty) {
        throw Exception('Missing required fields: name, description, prize, category');
      }
      
      if (award.category != 'weekly' && award.category != 'season') {
        throw Exception('Category must be either "weekly" or "season"');
      }
      
      // Prepare award data (same as backend)
      // Backend uses title/subtitle, but our model uses name/description
      // Backend extracts from criteria, but we store in criteria
      final awardData = <String, dynamic>{
        'id': award.awardId.isNotEmpty ? award.awardId : 'award_${DateTime.now().millisecondsSinceEpoch}',
        'title': award.name,
        'subtitle': award.description,
        'iconCode': award.iconCodeString,
        'colorHex': award.colorHex,
        'prize': award.prize,
        'rules': award.rules,
        'notes': award.notes,
        'category': award.category,
        'position': award.position,
        'displayOrder': award.displayOrder,
        'isActive': award.isActive,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      };
      
      // Create document in Firestore (same as backend)
      final docRef = await _firestore
          .collection(FirestoreCollections.awards)
          .add(awardData);
      
      // Fetch the created document to get server timestamps (same as backend)
      final createdDoc = await docRef.get();
      final createdData = createdDoc.data();
      if (createdData == null) {
        throw Exception('Failed to retrieve created award');
      }
      
      // Remove the stored 'id' field to avoid overwriting the document ID (same as backend)
      final createdDataWithoutId = Map<String, dynamic>.from(createdData);
      createdDataWithoutId.remove('id');
      
      // Convert Firestore Timestamps to DateTime
      final createdAt = createdData['createdAt'];
      final updatedAt = createdData['updatedAt'];
      
      DateTime? createdAtDate;
      if (createdAt != null) {
        if (createdAt is Timestamp) {
          createdAtDate = createdAt.toDate();
        } else if (createdAt is DateTime) {
          createdAtDate = createdAt;
        }
      }
      
      DateTime? updatedAtDate;
      if (updatedAt != null) {
        if (updatedAt is Timestamp) {
          updatedAtDate = updatedAt.toDate();
        } else if (updatedAt is DateTime) {
          updatedAtDate = updatedAt;
        }
      }
      
      // Build response (same format as backend)
      final createdAwardData = <String, dynamic>{
        'awardId': docRef.id,
        ...createdDataWithoutId,
        if (createdAtDate != null) 'createdAt': createdAtDate,
        if (updatedAtDate != null) 'updatedAt': updatedAtDate,
      };
      
      return AwardModel.fromJson(createdAwardData);
    } catch (e) {
      print('Error creating award: $e');
      rethrow;
    }
  }

  /// Update award
  /// Writes directly to Firestore, matching backend logic
  Future<AwardModel> updateAward(String awardId, AwardModel award) async {
    try {
      // Get current user for updatedBy (same as backend)
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }
      
      // Check if document exists (same as backend)
      final docRef = _firestore
          .collection(FirestoreCollections.awards)
          .doc(awardId);
      
      final doc = await docRef.get();
      if (!doc.exists) {
        throw Exception('Award not found');
      }
      
      // Validate category if provided (same as backend)
      if (award.category.isNotEmpty && 
          award.category != 'weekly' && award.category != 'season') {
        throw Exception('Category must be either "weekly" or "season"');
      }
      
      // Prepare update data (same as backend)
      // Remove fields that shouldn't be updated directly
      final updateData = <String, dynamic>{
        'title': award.name,
        'subtitle': award.description,
        'iconCode': award.iconCodeString,
        'colorHex': award.colorHex,
        'prize': award.prize,
        'rules': award.rules,
        'notes': award.notes,
        'category': award.category,
        'position': award.position,
        'displayOrder': award.displayOrder,
        'isActive': award.isActive,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      };
      
      // Note: Backend removes 'id' and 'createdAt' from updateData
      // We don't include them in the first place, so no need to remove
      
      // Update document in Firestore (same as backend)
      await docRef.update(updateData);
      
      // Fetch the updated document (same as backend)
      final updatedDoc = await docRef.get();
      final updatedData = updatedDoc.data();
      if (updatedData == null) {
        throw Exception('Failed to retrieve updated award');
      }
      
      // Remove the stored 'id' field to avoid overwriting the document ID (same as backend)
      final updatedDataWithoutId = Map<String, dynamic>.from(updatedData);
      updatedDataWithoutId.remove('id');
      
      // Convert Firestore Timestamps to DateTime (same as backend)
      final createdAt = updatedData['createdAt'];
      final updatedAt = updatedData['updatedAt'];
      
      DateTime? createdAtDate;
      if (createdAt != null) {
        if (createdAt is Timestamp) {
          createdAtDate = createdAt.toDate();
        } else if (createdAt is DateTime) {
          createdAtDate = createdAt;
        }
      }
      
      DateTime? updatedAtDate;
      if (updatedAt != null) {
        if (updatedAt is Timestamp) {
          updatedAtDate = updatedAt.toDate();
        } else if (updatedAt is DateTime) {
          updatedAtDate = updatedAt;
        }
      }
      
      // Build response (same format as backend)
      final updatedAwardData = <String, dynamic>{
        'awardId': updatedDoc.id,
        ...updatedDataWithoutId,
        if (createdAtDate != null) 'createdAt': createdAtDate,
        if (updatedAtDate != null) 'updatedAt': updatedAtDate,
      };
      
      return AwardModel.fromJson(updatedAwardData);
    } catch (e) {
      print('Error updating award: $e');
      rethrow;
    }
  }

  /// Delete award
  /// Deletes directly from Firestore, matching backend logic
  Future<bool> deleteAward(String awardId) async {
    try {
      // Check if document exists (same as backend)
      final docRef = _firestore
          .collection(FirestoreCollections.awards)
          .doc(awardId);
      
      final doc = await docRef.get();
      if (!doc.exists) {
        throw Exception('Award not found');
      }
      
      // Delete document from Firestore (same as backend)
      await docRef.delete();
      
      return true;
    } catch (e) {
      print('Error deleting award: $e');
      rethrow;
    }
  }
}

