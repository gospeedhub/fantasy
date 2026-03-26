import 'package:flutter_test/flutter_test.dart';
// ignore_for_file: subtype_of_sealed_class
import 'package:mocktail/mocktail.dart';
// ignore_for_file: unused_import
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_auth_service.dart';
import 'package:gospeed_hub_admin_panel/models/admin/admin_user_model.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_presence_service.dart';
import '../../mocks.dart';

void main() {
  late AdminAuthService authService;
  late MockFirebaseAuth mockAuth;
  late MockFirebaseFirestore mockFirestore;
  late MockUser mockUser;
  late MockCollectionReference mockCollection;
  late MockDocumentReference mockDocRef;
  late MockDocumentSnapshot mockDocSnapshot;
  late MockQuery mockQuery;
  late MockQuerySnapshot mockQuerySnapshot;
  late MockAdminPresenceService mockPresence;
  late MockGoogleSignIn mockGoogleSignIn;

  setUp(() {
    Get.testMode = true;
    mockAuth = MockFirebaseAuth();
    mockFirestore = MockFirebaseFirestore();
    mockGoogleSignIn = MockGoogleSignIn();
    mockPresence = MockAdminPresenceService();
    mockUser = MockUser();
    mockCollection = MockCollectionReference();
    mockDocRef = MockDocumentReference();
    mockDocSnapshot = MockDocumentSnapshot();
    mockQuery = MockQuery();
    mockQuerySnapshot = MockQuerySnapshot();

    // Default mock behaviors
    when(() => mockAuth.authStateChanges()).thenAnswer((_) => Stream.value(null));
    
    authService = AdminAuthService(
      auth: mockAuth,
      firestore: mockFirestore,
      googleSignIn: mockGoogleSignIn,
    );
    
    // Register mock presence service if needed by the auth service
    Get.put<AdminPresenceService>(mockPresence);
    Get.put(authService);
  });

  tearDown(() {
    Get.delete<AdminAuthService>();
    Get.delete<AdminPresenceService>();
  });

  group('AdminAuthService - Session Persistence', () {
    test('test_should_restore_admin_session_when_firebase_user_exists', () async {
      // Arrange
      final testUid = 'admin_123';
      final adminData = {
        'userId': testUid,
        'email': 'admin@test.com',
        'displayName': 'Test Admin',
        'role': 'admin',
        'isActive': true,
        'permissions': ['all'],
      };

      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockUser.uid).thenReturn(testUid);
      when(() => mockUser.email).thenReturn('admin@test.com');
      when(() => mockUser.displayName).thenReturn('Test Admin');

      when(() => mockFirestore.collection('adminUsers')).thenReturn(mockCollection);
      when(() => mockCollection.doc(testUid)).thenReturn(mockDocRef);
      when(() => mockDocRef.get()).thenAnswer((_) async => mockDocSnapshot);
      when(() => mockDocSnapshot.exists).thenReturn(true);
      when(() => mockDocSnapshot.data()).thenReturn(adminData);
      when(() => mockDocSnapshot.id).thenReturn(testUid);

      // We need to re-initialize because authStateChanges is listened to in onInit
      when(() => mockAuth.authStateChanges()).thenAnswer((_) => Stream.value(mockUser));

      // Act
      authService.onInit(); // Re-trigger onInit to listen to the new stream
      
      // Wait for async operations to complete
      await Future.delayed(Duration.zero);

      // Assert
      expect(authService.isInitialized.value, isTrue);
      expect(authService.isAdmin.value, isTrue);
      expect(authService.currentAdmin.value, isNotNull);
      expect(authService.currentAdmin.value!.userId, testUid);
      expect(authService.isLoading.value, isFalse);
    });

    test('test_should_handle_inactive_admin_by_setting_isAdmin_false', () async {
      // Arrange
      final testUid = 'banned_admin';
      final adminData = {
        'userId': testUid,
        'role': 'admin',
        'isActive': false,
      };

      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockUser.uid).thenReturn(testUid);
      
      when(() => mockFirestore.collection('adminUsers')).thenReturn(mockCollection);
      when(() => mockCollection.doc(testUid)).thenReturn(mockDocRef);
      when(() => mockDocRef.get()).thenAnswer((_) async => mockDocSnapshot);
      when(() => mockDocSnapshot.exists).thenReturn(true);
      when(() => mockDocSnapshot.data()).thenReturn(adminData);
      when(() => mockDocSnapshot.id).thenReturn(testUid);

      when(() => mockAuth.authStateChanges()).thenAnswer((_) => Stream.value(mockUser));

      // Act
      authService.onInit();
      await Future.delayed(Duration.zero);

      // Assert
      expect(authService.isInitialized.value, isTrue);
      expect(authService.isAdmin.value, isFalse);
      expect(authService.isLoading.value, isFalse);
    });
  });

  group('AdminAuthService - loginAsAdmin', () {
    test('test_should_login_successfully_and_verify_admin_status', () async {
      // Arrange
      final email = 'admin@test.com';
      final password = 'password123';
      final testUid = 'admin_uid';
      
      when(() => mockAuth.signInWithEmailAndPassword(email: email, password: password))
          .thenAnswer((_) async => MockUserCredential());
      
      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockUser.uid).thenReturn(testUid);
      
      when(() => mockFirestore.collection('adminUsers')).thenReturn(mockCollection);
      when(() => mockCollection.doc(testUid)).thenReturn(mockDocRef);
      when(() => mockDocRef.get()).thenAnswer((_) async => mockDocSnapshot);
      when(() => mockDocSnapshot.exists).thenReturn(true);
      when(() => mockDocSnapshot.data()).thenReturn({
        'userId': testUid,
        'role': 'super_admin',
        'isActive': true,
        'permissions': ['*'],
      });
      when(() => mockDocSnapshot.id).thenReturn(testUid);

      // Act
      final result = await authService.loginAsAdmin(email, password);

      // Assert
      expect(result, isTrue);
      expect(authService.isAdmin.value, isTrue);
      verify(() => mockAuth.signInWithEmailAndPassword(email: email, password: password)).called(1);
    });
  });

  group('AdminAuthService - logout', () {
    test('test_should_clear_state_on_logout', () async {
      // Arrange
      when(() => mockAuth.signOut()).thenAnswer((_) async => {});

      // Act
      await authService.logout();

      // Assert
      expect(authService.isAdmin.value, isFalse);
      expect(authService.currentAdmin.value, isNull);
      verify(() => mockAuth.signOut()).called(1);
    });
  });
}
