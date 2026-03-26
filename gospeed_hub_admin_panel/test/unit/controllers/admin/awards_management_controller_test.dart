import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:gospeed_hub_admin_panel/controllers/admin/awards_management_controller.dart';
import 'package:gospeed_hub_admin_panel/services/admin/awards_admin_service.dart';
import 'package:gospeed_hub_admin_panel/constants/firestore_collections.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}
class MockUser extends Mock implements User {}

void main() {
  late FakeFirebaseFirestore fakeFirestore;
  late MockFirebaseAuth mockAuth;
  late MockUser mockUser;
  late AwardsAdminService service;
  late AwardsManagementController controller;

  setUp(() {
    fakeFirestore = FakeFirebaseFirestore();
    mockAuth = MockFirebaseAuth();
    mockUser = MockUser();
    
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.uid).thenReturn('admin_id');
    
    Get.testMode = true;
    service = AwardsAdminService(firestore: fakeFirestore, auth: mockAuth);
    Get.put(service);
    
    controller = Get.put(AwardsManagementController());
  });

  tearDown(() {
    Get.reset();
  });

  group('AwardsManagementController - Real-time Sync', () {
    test('Automatically populates awards list on init', () async {
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Award 1',
        'category': 'weekly',
        'position': 1,
      });

      // Give some time for stream to emit
      await Future.delayed(Duration(milliseconds: 100));
      
      expect(controller.awards.length, 1);
      expect(controller.awards.first.name, 'Award 1');
    });

    test('Reflects deletions in real-time', () async {
      final docRef = await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Award to delete',
        'category': 'weekly',
      });

      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards.length, 1);

      await docRef.delete();
      
      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards, isEmpty);
    });

    test('Reflects updates in real-time', () async {
      final docRef = await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Original Title',
        'category': 'weekly',
      });

      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards.first.name, 'Original Title');

      await docRef.update({'title': 'Updated Title'});
      
      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards.first.name, 'Updated Title');
    });

    test('Handles category filtering reactively', () async {
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Weekly 1',
        'category': 'weekly',
      });
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Season 1',
        'category': 'season',
      });

      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards.length, 2);

      controller.loadAwards(category: 'weekly');
      
      await Future.delayed(Duration(milliseconds: 100));
      expect(controller.awards.length, 1);
      expect(controller.awards.first.category, 'weekly');
    });
  });
}
