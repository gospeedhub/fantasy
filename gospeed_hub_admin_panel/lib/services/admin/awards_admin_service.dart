import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../models/admin/award_model.dart';
import '../../constants/firestore_collections.dart';

/// Service for award management operations
/// Handles CRUD operations for awards
/// All operations read/write directly from/to Firestore (matching backend logic)
class AwardsAdminService extends GetxService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  AwardsAdminService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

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

  /// Real-time stream of all awards
  Stream<List<AwardModel>> awardsStream({String? category}) {
    Query query = _firestore.collection(FirestoreCollections.awards);
    if (category != null && category.isNotEmpty) {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        
        final dataWithoutId = Map<String, dynamic>.from(data);
        dataWithoutId.remove('id');

        final createdAt = data['createdAt'];
        final updatedAt = data['updatedAt'];

        DateTime? createdAtDate;
        if (createdAt != null) {
          if (createdAt is Timestamp) createdAtDate = createdAt.toDate();
          else if (createdAt is DateTime) createdAtDate = createdAt;
        }

        DateTime? updatedAtDate;
        if (updatedAt != null) {
          if (updatedAt is Timestamp) updatedAtDate = updatedAt.toDate();
          else if (updatedAt is DateTime) updatedAtDate = updatedAt;
        }

        final awardData = <String, dynamic>{
          'awardId': doc.id,
          ...dataWithoutId,
          if (createdAtDate != null) 'createdAt': createdAtDate,
          if (updatedAtDate != null) 'updatedAt': updatedAtDate,
        };

        return AwardModel.fromJson(awardData);
      }).toList();
    });
  }

  /// Get gameweek config (current and total)
  Future<Map<String, int>> getGameweekConfig() async {
    final doc = await _firestore.collection(FirestoreCollections.systemConfig).doc('gameweekConfig').get();
    if (!doc.exists) return {'current': 1, 'total': 38};
    final data = doc.data()!;
    return {
      'current': data['currentGameweek'] ?? 1,
      'total': data['totalGameweeks'] ?? 38,
    };
  }

  /// Get available gameweeks
  Future<List<int>> getAvailableGameweeks({String season = '2025/26'}) async {
    final safeSeason = season.replaceAll('/', '-');
    final rankings = await _firestore
        .collection(FirestoreCollections.gameweekRankings)
        .where('season', isEqualTo: safeSeason)
        .get();

    if (rankings.docs.isNotEmpty) {
      return rankings.docs
          .map((doc) => doc.data()['gameweek'] as int?)
          .where((gw) => gw != null)
          .cast<int>()
          .toList()..sort();
    }
    return [];
  }

  /// Get weekly winners
  Future<List<Map<String, dynamic>>> getWeeklyWinners(int gameweek, {String season = '2025/26'}) async {
    final safeSeason = season.replaceAll('/', '-');
    final docId = 'gw_${gameweek}_$safeSeason';
    final doc = await _firestore.collection(FirestoreCollections.weeklyWinners).doc(docId).get();
    
    if (!doc.exists) return [];
    
    final data = doc.data()!;
    if (data.containsKey('winners')) {
      final List<dynamic> winnersList = data['winners'] as List<dynamic>;
      return winnersList.map((w) {
        final winnerData = w as Map<String, dynamic>;
        return {
          'userId': winnerData['userId'] ?? '',
          'displayName': winnerData['displayName'] ?? 'Unknown User',
          'teamName': winnerData['teamName'] ?? 'No Team',
          'points': ((winnerData['gameweekPoints'] ?? winnerData['totalPoints'] ?? winnerData['points']) as num? ?? 0).toInt(),
          'rank': winnerData['rank'] ?? 1,
          'gameweek': data['gameweek'] ?? gameweek,
          'season': data['originalSeason'] ?? season,
        };
      }).toList();
    }
    return [];
  }

  /// Get live gameweek rankings
  Future<List<Map<String, dynamic>>> getLiveGameweekRankings(int gameweek, {String season = '2025/26'}) async {
    final safeSeason = season.replaceAll('/', '-');
    final rankingsDocId = '${gameweek}_$safeSeason';
    final rankingsDoc = await _firestore
        .collection(FirestoreCollections.gameweekRankings)
        .doc(rankingsDocId)
        .get();

    if (rankingsDoc.exists) {
      final data = rankingsDoc.data()!;
      final List<dynamic> standings = data['standings'] ?? data['rankings'] ?? [];

      final contenders = standings.cast<Map<String, dynamic>>().toList();
      contenders.sort((a, b) {
        int ptsA = ((a['gameweekPoints'] ?? a['totalPoints'] ?? a['points']) as num? ?? 0).toInt();
        int ptsB = ((b['gameweekPoints'] ?? b['totalPoints'] ?? b['points']) as num? ?? 0).toInt();
        return ptsB.compareTo(ptsA);
      });

      final top3Raw = contenders.take(3).toList();
      final List<Map<String, dynamic>> results = [];

      for (int i = 0; i < top3Raw.length; i++) {
        final r = top3Raw[i];
        results.add({
          'userId': (r['userId'] as String? ?? '').trim(),
          'displayName': r['userDisplayName'] ?? r['displayName'] ?? 'Unknown User',
          'teamName': r['teamName'] ?? 'No Team',
          'points': ((r['gameweekPoints'] ?? r['totalPoints'] ?? r['points']) as num? ?? 0).toInt(),
          'rank': r['rank'] ?? (i + 1),
          'gameweek': gameweek,
          'season': season,
          'isOngoing': true,
        });
      }
      return results;
    }
    return [];
  }

  /// Get seasonal winners (finalized or live top 3)
  Future<List<Map<String, dynamic>>> getSeasonalWinners({String season = '2025/26'}) async {
    final safeSeason = season.replaceAll('/', '-');
    
    // 1. Try finalized
    final finalizedDoc = await _firestore.collection(FirestoreCollections.seasonWinners).doc('season_$safeSeason').get();
    if (finalizedDoc.exists) {
      final data = finalizedDoc.data()!;
      if (data.containsKey('winners')) {
        final List<dynamic> winnersList = data['winners'] as List<dynamic>;
        return winnersList.map((w) {
          final winnerData = w as Map<String, dynamic>;
          return {
            'userId': winnerData['userId'] ?? '',
            'displayName': winnerData['displayName'] ?? 'Unknown User',
            'teamName': winnerData['teamName'] ?? 'No Team',
            'points': ((winnerData['totalPoints'] as num?) ?? 0).toInt(),
            'rank': winnerData['rank'] ?? 1,
            'season': data['originalSeason'] ?? season,
            'isOngoing': false,
          };
        }).toList();
      }
    }

    // 2. Fallback to live rankings
    final rankingsDoc = await _firestore.collection(FirestoreCollections.seasonalRankings).doc(safeSeason).get();
    if (rankingsDoc.exists) {
      final data = rankingsDoc.data()!;
      final rankingsList = (data['rankings'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      
      final contenders = rankingsList.toList();
      contenders.sort((a, b) {
        int ptsA = ((a['totalSeasonPoints'] ?? a['seasonPoints'] ?? a['points']) as num? ?? 0).toInt();
        int ptsB = ((b['totalSeasonPoints'] ?? b['seasonPoints'] ?? b['points']) as num? ?? 0).toInt();
        return ptsB.compareTo(ptsA);
      });

      final top3Raw = contenders.take(3).toList();
      final List<Map<String, dynamic>> results = [];
      
      for (int i = 0; i < top3Raw.length; i++) {
        final r = top3Raw[i];
        results.add({
          'userId': r['userId'],
          'displayName': r['displayName'] ?? r['userDisplayName'] ?? 'Unknown User',
          'teamName': r['teamName'] ?? 'No Team',
          'rank': r['rank'] ?? (i + 1),
          'points': ((r['totalSeasonPoints'] ?? r['points']) as num? ?? 0).toInt(),
          'isOngoing': true,
        });
      }
      return results;
    }
    return [];
  }

  /// Get prediction winners
  Future<List<Map<String, dynamic>>> getPredictionWinners({String season = '2025/26'}) async {
    final safeSeason = season.replaceAll('/', '-');
    final docId = 'pred_$safeSeason';
    final doc = await _firestore.collection(FirestoreCollections.seasonPredictionWinners).doc(docId).get();
    
    if (!doc.exists) return [];
    
    final data = doc.data()!;
    if (data.containsKey('winners')) {
      final List<dynamic> winnersList = data['winners'] as List<dynamic>;
      return winnersList.map((w) {
        final winnerData = w as Map<String, dynamic>;
        return {
          'winnerUserId': winnerData['userId'] ?? '',
          'winnerDisplayName': winnerData['displayName'] ?? 'Unknown User',
          'winnerTeamName': winnerData['teamName'] ?? 'No Team',
          'winnerPredictedTeam': data['actualWinnerTeamName'] ?? '',
          'rank': winnerData['rank'] ?? 1,
          'totalCorrectPredictors': data['totalCorrectPredictors'] ?? 1,
          'season': data['originalSeason'] ?? season,
        };
      }).toList();
    }
    return [];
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
      if (award.name.isEmpty ||
          award.description.isEmpty ||
          award.prize.isEmpty ||
          award.category.isEmpty) {
        throw Exception(
          'Missing required fields: name, description, prize, category',
        );
      }

      if (award.category != 'weekly' &&
          award.category != 'season' &&
          award.category != 'prediction' &&
          award.category != 'tournament') {
        throw Exception(
          'Category must be either "weekly", "season", "prediction", or "tournament"',
        );
      }

      // Prepare award data (same as backend)
      // Backend uses title/subtitle, but our model uses name/description
      // Backend extracts from criteria, but we store in criteria
      final awardData = <String, dynamic>{
        'id': award.awardId.isNotEmpty
            ? award.awardId
            : 'award_${DateTime.now().millisecondsSinceEpoch}',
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
          award.category != 'weekly' &&
          award.category != 'season' &&
          award.category != 'tournament') {
        throw Exception('Category must be either "weekly", "season", or "tournament"');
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

  /// Get bracket/tournament winners
  Future<List<Map<String, dynamic>>> getTournamentWinners({String season = '2026'}) async {
    try {
      final docId = 'bracket_$season';
      final doc = await _firestore.collection('bracket_winners').doc(docId).get();
      
      if (!doc.exists) return [];
      
      final data = doc.data()!;
      if (data.containsKey('winners')) {
        final List<dynamic> winnersList = data['winners'] as List<dynamic>;
        return winnersList.map((w) {
          final winnerData = w as Map<String, dynamic>;
          return {
            'userId': winnerData['userId'] ?? '',
            'displayName': winnerData['displayName'] ?? 'Unknown User',
            'teamName': winnerData['teamName'] ?? 'No Team',
            'points': ((winnerData['accuracyScore'] ?? 0) as num).toInt(),
            'rank': winnerData['rank'] ?? 1,
            'participation': winnerData['participationCount'] ?? 0,
            'season': data['season'] ?? season,
          };
        }).toList();
      }
      return [];
    } catch (e) {
      print('Error fetching tournament winners: $e');
      return [];
    }
  }
}
