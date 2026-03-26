import 'package:flutter_test/flutter_test.dart';
import 'package:fantasy_league/models/user_model.dart';

void main() {
  group('UserModel', () {
    final now = DateTime.now();
    final uid = 'test-uid';
    final email = 'test@example.com';
    final displayName = 'Test User';
    final photoURL = 'https://example.com/photo.jpg';

    test('should initialize correctly with constructor', () {
      final user = UserModel(
        uid: uid,
        email: email,
        displayName: displayName,
        photoURL: photoURL,
        createdAt: now,
        totalPoints: 100,
        totalReferrals: 5,
        referralLevel: 2,
      );

      expect(user.uid, equals(uid));
      expect(user.email, equals(email));
      expect(user.displayName, equals(displayName));
      expect(user.photoURL, equals(photoURL));
      expect(user.createdAt, equals(now));
      expect(user.totalPoints, equals(100));
      expect(user.totalReferrals, equals(5));
      expect(user.referralLevel, equals(2));
      expect(user.hasReceivedTeamDraftingPoints, isFalse);
    });

    test('should serialize to map correctly', () {
      final user = UserModel(
        uid: uid,
        email: email,
        displayName: displayName,
        createdAt: now,
      );

      final map = user.toMap();

      expect(map['uid'], equals(uid));
      expect(map['email'], equals(email));
      expect(map['displayName'], equals(displayName));
      expect(map['createdAt'], equals(now.toIso8601String()));
      expect(map['totalPoints'], equals(0));
    });

    test('should deserialize from map correctly', () {
      final map = {
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'createdAt': now.toIso8601String(),
        'totalPoints': 100,
        'hasReceivedTeamDraftingPoints': true,
      };

      final user = UserModel.fromMap(map);

      expect(user.uid, equals(uid));
      expect(user.email, equals(email));
      expect(user.displayName, equals(displayName));
      expect(user.totalPoints, equals(100));
      expect(user.hasReceivedTeamDraftingPoints, isTrue);
    });

    test('should handle null/missing fields in fromMap gracefully', () {
      final map = {
        'uid': uid,
        'email': email,
        // missing other fields
      };

      final user = UserModel.fromMap(map);

      expect(user.uid, equals(uid));
      expect(user.email, equals(email));
      expect(user.displayName, isNull);
      expect(user.totalPoints, equals(0));
      expect(user.hasReceivedTeamDraftingPoints, isFalse);
    });

    test('should copy correctly with copyWith', () {
      final user = UserModel(
        uid: uid,
        email: email,
        createdAt: now,
        totalPoints: 50,
      );

      final updatedUser = user.copyWith(
        displayName: 'New Name',
        totalPoints: 75,
      );

      expect(updatedUser.uid, equals(uid)); // Remains same
      expect(updatedUser.email, equals(email)); // Remains same
      expect(updatedUser.displayName, equals('New Name')); // Updated
      expect(updatedUser.totalPoints, equals(75)); // Updated
      expect(user.totalPoints, equals(50)); // Original remains unchanged
    });

    test('should correctly compute available drafting points', () {
      final user = UserModel(
        uid: uid,
        email: email,
        createdAt: now,
        draftingPoints: 100,
        usedDraftingPoints: 40,
      );

      expect(user.availableDraftingPoints, equals(60));
      expect(user.draftingPointsUsagePercentage, equals(0.4));
      expect(user.hasDraftingPoints, isTrue);
    });

    test('should handle zero drafting points in computation', () {
      final user = UserModel(
        uid: uid,
        email: email,
        createdAt: now,
        draftingPoints: 0,
        usedDraftingPoints: 0,
      );

      expect(user.availableDraftingPoints, equals(0));
      expect(user.draftingPointsUsagePercentage, equals(0.0));
      expect(user.hasDraftingPoints, isFalse);
    });

    test('should compute team points contribution correctly', () {
      final user = UserModel(
        uid: uid,
        email: email,
        createdAt: now,
        totalPoints: 200,
        teamPoints: 50,
      );

      expect(user.teamPointsContribution, equals(0.25));
      expect(user.hasTeamPoints, isTrue);
    });
  });
}
