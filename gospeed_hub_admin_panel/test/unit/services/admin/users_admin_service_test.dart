import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:gospeed_hub_admin_panel/services/admin/users_admin_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

class MockAdminAuthService extends GetxController implements AdminAuthService {
  final RxString adminDocumentId = 'admin1'.obs;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeFirebaseFirestore fakeFirestore;
  late UsersAdminService service;
  late MockAdminAuthService mockAuthService;

  setUp(() {
    fakeFirestore = FakeFirebaseFirestore();
    Get.testMode = true;
    mockAuthService = MockAdminAuthService();
    Get.put<AdminAuthService>(mockAuthService);
    service = UsersAdminService(firestore: fakeFirestore);
  });

  tearDown(() {
    Get.reset();
  });

  group('UsersAdminService - Status Management', () {
    test('suspendUser sets suspendedUntil and isSuspended', () async {
      await fakeFirestore.collection('users').doc('user1').set({
        'email': 'user1@test.com',
      });

      final duration = const Duration(days: 7);
      final success = await service.suspendUser('user1', 'Bad behavior', duration: duration);

      expect(success, true);
      final doc = await fakeFirestore.collection('users').doc('user1').get();
      expect(doc.data()!['isSuspended'], true);
      expect(doc.data()!['suspendedUntil'], isNotNull);
      expect(doc.data()!['isBanned'], false);
    });

    test('banUser sets isBanned and clears isSuspended', () async {
      await fakeFirestore.collection('users').doc('user1').set({
        'isSuspended': true,
        'suspendedUntil': Timestamp.now(),
      });

      final success = await service.banUser('user1', 'Extremely bad behavior');

      expect(success, true);
      final doc = await fakeFirestore.collection('users').doc('user1').get();
      expect(doc.data()!['isBanned'], true);
      expect(doc.data()!['isSuspended'], false);
      expect(doc.data()!['suspendedUntil'], isNull);
    });

    test('unsuspendUser clears suspension fields', () async {
      await fakeFirestore.collection('users').doc('user1').set({
        'isSuspended': true,
        'suspendedUntil': Timestamp.now(),
      });

      final success = await service.unsuspendUser('user1');

      expect(success, true);
      final doc = await fakeFirestore.collection('users').doc('user1').get();
      expect(doc.data()!['isSuspended'], false);
      expect(doc.data()!['suspendedUntil'], isNull);
    });

    test('unbanUser clears isBanned', () async {
      await fakeFirestore.collection('users').doc('user1').set({
        'isBanned': true,
      });

      final success = await service.unbanUser('user1');

      expect(success, true);
      final doc = await fakeFirestore.collection('users').doc('user1').get();
      expect(doc.data()!['isBanned'], false);
    });

    test('Self-action restriction returns false for suspend/ban', () async {
      mockAuthService.adminDocumentId.value = 'admin1';
      
      final suspendResult = await service.suspendUser('admin1', 'test');
      expect(suspendResult, false);
      
      final banResult = await service.banUser('admin1', 'test');
      expect(banResult, false);

      expect(
        () => service.deleteUser(userId: 'admin1', isAdmin: true),
        throwsA(isA<Exception>()),
      );
    });

    test('suspendUser synchronizes isActive, isSuspended, and isBanned for admins', () async {
      await fakeFirestore.collection('users').doc('admin2').set({'email': 'a2@t.com'});
      await fakeFirestore.collection('adminUsers').doc('admin2').set({
        'email': 'a2@t.com',
        'isActive': true,
      });

      await service.suspendUser('admin2', 'testing');

      final userDoc = await fakeFirestore.collection('users').doc('admin2').get();
      final adminDoc = await fakeFirestore.collection('adminUsers').doc('admin2').get();

      expect(userDoc.data()!['isSuspended'], true);
      expect(adminDoc.data()!['isActive'], false);
      expect(adminDoc.data()!['isSuspended'], true);
      expect(adminDoc.data()!['isBanned'], false);
    });

    test('unsuspendUser synchronizes isActive and isSuspended for admins', () async {
      await fakeFirestore.collection('users').doc('admin2').set({
        'isSuspended': true,
      });
      await fakeFirestore.collection('adminUsers').doc('admin2').set({
        'isActive': false,
        'isSuspended': true,
      });

      await service.unsuspendUser('admin2');

      final userDoc = await fakeFirestore.collection('users').doc('admin2').get();
      final adminDoc = await fakeFirestore.collection('adminUsers').doc('admin2').get();

      expect(userDoc.data()!['isSuspended'], false);
      expect(adminDoc.data()!['isActive'], true);
      expect(adminDoc.data()!['isSuspended'], false);
    });

    test('banUser synchronizes isActive, isBanned, and isSuspended for admins', () async {
      await fakeFirestore.collection('users').doc('admin2').set({
        'isSuspended': true,
      });
      await fakeFirestore.collection('adminUsers').doc('admin2').set({
        'isActive': true,
        'isSuspended': true,
      });

      await service.banUser('admin2', 'testing');

      final userDoc = await fakeFirestore.collection('users').doc('admin2').get();
      final adminDoc = await fakeFirestore.collection('adminUsers').doc('admin2').get();

      expect(userDoc.data()!['isBanned'], true);
      expect(userDoc.data()!['isSuspended'], false);
      expect(adminDoc.data()!['isActive'], false);
      expect(adminDoc.data()!['isBanned'], true);
      expect(adminDoc.data()!['isSuspended'], false);
    });

    test('unbanUser synchronizes isActive and isBanned for admins', () async {
      await fakeFirestore.collection('users').doc('admin2').set({
        'isBanned': true,
      });
      await fakeFirestore.collection('adminUsers').doc('admin2').set({
        'isActive': false,
        'isBanned': true,
      });

      await service.unbanUser('admin2');

      final userDoc = await fakeFirestore.collection('users').doc('admin2').get();
      final adminDoc = await fakeFirestore.collection('adminUsers').doc('admin2').get();

      expect(userDoc.data()!['isBanned'], false);
      expect(adminDoc.data()!['isActive'], true);
      expect(adminDoc.data()!['isBanned'], false);
    });
  });

  group('UsersAdminService - Real-time Users Stream', () {
    test('Emits merged list of regular and admin users', () async {
      await fakeFirestore.collection('users').doc('user1').set({
        'email': 'user1@test.com',
        'displayName': 'User One',
      });

      await fakeFirestore.collection('adminUsers').doc('admin1').set({
        'email': 'admin1@test.com',
        'displayName': 'Admin One',
        'role': 'super_admin',
      });

      final firstEmit = await service.usersStream().first;
      
      expect(firstEmit.length, 2);
      
      final admin = firstEmit.firstWhere((u) => u['id'] == 'admin1');
      final normal = firstEmit.firstWhere((u) => u['id'] == 'user1');
      
      expect(admin['isAdmin'], true);
      expect(admin['userType'], 'admin');
      expect(normal['isAdmin'], false);
      expect(normal['userType'], 'normal');
    });

    test('Reflects updates in real-time', () async {
      // 1. Initially empty
      expect(await service.usersStream().first, isEmpty);

      // 2. Add a user
      await fakeFirestore.collection('users').doc('user1').set({
        'email': 'user1@test.com',
        'displayName': 'User One',
      });

      // Get NEW stream instance for next verify
      final secondEmit = await service.usersStream().first;
      expect(secondEmit.length, 1);
      expect(secondEmit.first['id'], 'user1');

      // 3. Update the user
      await fakeFirestore.collection('users').doc('user1').update({
        'displayName': 'Updated User One',
      });

      final thirdEmit = await service.usersStream().first;
      expect(thirdEmit.first['displayName'], 'Updated User One');
    });
  });
}
