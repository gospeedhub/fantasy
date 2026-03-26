import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:get/get.dart';

import '../../constants/firestore_collections.dart';
import '../../models/admin/admin_invite_model.dart';

class AdminInviteService extends GetxService {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  AdminInviteService({FirebaseFirestore? firestore, FirebaseFunctions? functions}) 
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instance;

  Stream<List<AdminInvite>> pendingInvitesStream() {
    return _firestore
        .collection(FirestoreCollections.adminInvites)
        .where('used', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => AdminInvite.fromDoc(doc))
          .toList();
    });
  }

  Future<void> cancelInvite(String token) async {
    await _firestore
        .collection(FirestoreCollections.adminInvites)
        .doc(token)
        .delete();
  }


  Future<AdminInvite?> getInvite(String token) async {
    if (token.isEmpty) return null;
    final doc = await _firestore
        .collection(FirestoreCollections.adminInvites)
        .doc(token)
        .get();
    if (!doc.exists) return null;
    return AdminInvite.fromDoc(doc);
  }

  Future<void> markInviteUsed(String token, {String? adminUserId}) async {
    await _firestore
        .collection(FirestoreCollections.adminInvites)
        .doc(token)
        .update({
          'used': true,
          'usedAt': FieldValue.serverTimestamp(),
          if (adminUserId != null) 'adminUserId': adminUserId,
        });
  }

  Future<Map<String, dynamic>> createInvite({
    required String email,
    required String role,
    String? baseUrl,
  }) async {
    final callable = _functions.httpsCallable('createAdminInvite');
    final result = await callable.call({
      'email': email,
      'role': role,
      if (baseUrl != null) 'baseUrl': baseUrl,
    });
    return Map<String, dynamic>.from(result.data ?? {});
  }
}
