import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:gospeed_hub_admin_panel/services/admin/awards_admin_service.dart';
import 'package:gospeed_hub_admin_panel/constants/firestore_collections.dart';
import 'package:mocktail/mocktail.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}
class MockUser extends Mock implements User {}

void main() {
  late FakeFirebaseFirestore fakeFirestore;
  late MockFirebaseAuth mockAuth;
  late MockUser mockUser;
  late AwardsAdminService service;

  setUp(() {
    fakeFirestore = FakeFirebaseFirestore();
    mockAuth = MockFirebaseAuth();
    mockUser = MockUser();
    
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.uid).thenReturn('admin_id');
    
    service = AwardsAdminService(firestore: fakeFirestore, auth: mockAuth);
  });

  group('AwardsAdminService - awardsStream', () {
    test('Emits list of awards from Firestore', () async {
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Weekly Award',
        'category': 'weekly',
        'prize': '100 USD',
      });

      final awards = await service.awardsStream().first;
      expect(awards.length, 1);
      expect(awards.first.name, 'Weekly Award');
      expect(awards.first.category, 'weekly');
    });

    test('Filters awards by category', () async {
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Weekly Award',
        'category': 'weekly',
      });
      await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Season Award',
        'category': 'season',
      });

      final weeklyAwards = await service.awardsStream(category: 'weekly').first;
      expect(weeklyAwards.length, 1);
      expect(weeklyAwards.first.name, 'Weekly Award');
    });

    test('Reflects updates in real-time', () async {
      // 1. Initially empty
      expect(await service.awardsStream().first, isEmpty);

      // 2. Add an award
      final docRef = await fakeFirestore.collection(FirestoreCollections.awards).add({
        'title': 'Award 1',
        'category': 'weekly',
      });

      final secondEmit = await service.awardsStream().first;
      expect(secondEmit.length, 1);
      expect(secondEmit.first.name, 'Award 1');

      // 3. Update the award
      await docRef.update({'title': 'Updated Award 1'});

      final thirdEmit = await service.awardsStream().first;
      expect(thirdEmit.first.name, 'Updated Award 1');

      // 4. Delete the award
      await docRef.delete();
      final fourthEmit = await service.awardsStream().first;
      expect(fourthEmit, isEmpty);
    });
  });
}
