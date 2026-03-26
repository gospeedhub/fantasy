import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:mocktail/mocktail.dart';

import 'package:gospeed_hub_admin_panel/models/admin/admin_invite_model.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_invite_service.dart';
import 'package:gospeed_hub_admin_panel/constants/firestore_collections.dart';

class MockFirebaseFunctions extends Mock implements FirebaseFunctions {}

void main() {
  late FakeFirebaseFirestore fakeFirestore;
  late MockFirebaseFunctions mockFunctions;
  late AdminInviteService service;

  setUp(() {
    fakeFirestore = FakeFirebaseFirestore();
    mockFunctions = MockFirebaseFunctions();
    
    service = AdminInviteService(
      firestore: fakeFirestore,
      functions: mockFunctions,
    );
  });

  group('AdminInviteService - Pending Invites', () {
    test('pendingInvitesStream emits only unused invites', () async {
      final collection = fakeFirestore.collection(FirestoreCollections.adminInvites);
      
      await collection.doc('token1_used').set({
        'email': 'used@example.com',
        'role': 'admin',
        'used': true,
        'createdAt': DateTime.now().subtract(const Duration(days: 1)),
      });

      await collection.doc('token2_pending').set({
        'email': 'pending@example.com',
        'role': 'super_admin',
        'used': false,
        'createdAt': DateTime.now(),
      });

      final stream = service.pendingInvitesStream();
      final invites = await stream.first;
      expect(invites.length, 1);
      expect(invites.first.token, 'token2_pending');
      expect(invites.first.used, false);
      expect(invites.first.email, 'pending@example.com');
    });

    test('cancelInvite deletes the invite document', () async {
      final collection = fakeFirestore.collection(FirestoreCollections.adminInvites);
      await collection.doc('token_to_cancel').set({
        'email': 'cancel@example.com',
        'role': 'admin',
        'used': false,
        'createdAt': DateTime.now(),
      });

      final docBefore = await collection.doc('token_to_cancel').get();
      expect(docBefore.exists, true);

      await service.cancelInvite('token_to_cancel');

      final docAfter = await collection.doc('token_to_cancel').get();
      expect(docAfter.exists, false);
    });
  });
}
