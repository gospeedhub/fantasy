import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/usage_logging_service.dart';
import 'package:fantasy_league/services/fcm_service.dart';
import 'package:fantasy_league/services/notification_service.dart';
import 'package:fantasy_league/services/activity_tracking_service.dart';
import 'package:fantasy_league/services/session_tracking_service.dart';
import 'package:fantasy_league/services/toast_service.dart';
import 'package:fantasy_league/services/presence_service.dart';
import '../../mocks.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    Get.testMode = true;
    registerFallbackValue(MockAuthCredential());
  });

  late AuthService authService;
  late MockFirebaseAuth mockAuth;
  late MockFirebaseFunctions mockFunctions;
  late MockGoogleSignIn mockGoogleSignIn;
  late MockHttpsCallable mockCallable;
  late MockUsageLoggingService mockUsageLogging;
  late MockToastService mockToast;
  late MockSessionTrackingService mockSessionTracking;
  late MockStateClearService mockStateClear;
  late MockPresenceService mockPresenceService;
  late MockFCMService mockFCMService;
  late MockNotificationService mockNotificationService;
  late MockActivityTrackingService mockActivityTracking;

  setUp(() {
    mockAuth = MockFirebaseAuth();
    mockFunctions = MockFirebaseFunctions();
    mockGoogleSignIn = MockGoogleSignIn();
    mockCallable = MockHttpsCallable();
    mockUsageLogging = MockUsageLoggingService();
    mockToast = MockToastService();
    mockSessionTracking = MockSessionTrackingService();
    mockStateClear = MockStateClearService();
    mockPresenceService = MockPresenceService();
    mockFCMService = MockFCMService();
    mockNotificationService = MockNotificationService();
    mockActivityTracking = MockActivityTrackingService();

    // Register with GetX for internal AuthService lookups
    Get.put<UsageLoggingService>(mockUsageLogging);
    Get.put<ToastService>(mockToast);
    Get.put<SessionTrackingService>(mockSessionTracking);
    Get.put<PresenceService>(mockPresenceService);
    Get.put<FCMService>(mockFCMService);
    Get.put<NotificationService>(mockNotificationService);
    Get.put<ActivityTrackingService>(mockActivityTracking);

    // Default stubs to avoid null pointer warnings
    when(() => mockUsageLogging.logAction(any(),
            screen: any(named: 'screen'), metadata: any(named: 'metadata')))
        .thenAnswer((_) async => {});
    when(() => mockUsageLogging.logError(any(),
            screen: any(named: 'screen'),
            action: any(named: 'action'),
            metadata: any(named: 'metadata')))
        .thenAnswer((_) async => {});
    when(() => mockStateClear.clearAllUserState()).thenAnswer((_) async => {});
    when(() => mockStateClear.reinitializeForNewUser())
        .thenAnswer((_) async => {});
    when(() => mockFCMService.clearToken()).thenAnswer((_) async => {});
    when(() => mockSessionTracking.startOrRefreshSession(
            loginMethod: any(named: 'loginMethod'),
            entryPoint: any(named: 'entryPoint')))
        .thenAnswer((_) async => {});
    when(() => mockSessionTracking.endSession(reason: any(named: 'reason')))
        .thenAnswer((_) async => {});
    when(() => mockPresenceService.manualDisconnect())
        .thenAnswer((_) async => {});

    authService = AuthService(
      auth: mockAuth,
      functions: mockFunctions,
      googleSignIn: mockGoogleSignIn,
      stateClearService: mockStateClear,
      toastService: mockToast,
    );
  });

  tearDown(() {
    Get.reset();
  });

  group('AuthService - signUpWithEmailAndPassword', () {
    const email = 'test@example.com';
    const password = 'Password123';
    const displayName = 'Test User';

    test('should return UserCredential when sign up is successful', () async {
      // Arrange
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();
      when(() => mockCredential.user).thenReturn(mockUser);
      when(() => mockUser.updateDisplayName(any())).thenAnswer((_) async => {});
      
      when(() => mockAuth.createUserWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      )).thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.signUpWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
      );

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockAuth.createUserWithEmailAndPassword(email: email, password: password)).called(1);
      verify(() => mockUser.updateDisplayName(displayName)).called(1);
    });

    test('should return null and show toast when sign up fails with FirebaseAuthException', () async {
      // Arrange
      when(() => mockAuth.createUserWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      )).thenAnswer((_) async => throw FirebaseAuthException(code: 'email-already-in-use', message: 'Email already in use'));

      // Act
      final result = await authService.signUpWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
      );

      // Assert
      expect(result, isNull);
      verify(() => mockToast.error(any(that: contains('already exists')))).called(1);
    });
  });

  group('AuthService - signInWithEmailAndPassword', () {
    const email = 'test@example.com';
    const password = 'Password123';

    test('should return UserCredential when sign in is successful', () async {
      // Arrange
      final mockCredential = MockUserCredential();
      when(() => mockAuth.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      )).thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockAuth.signInWithEmailAndPassword(email: email, password: password)).called(1);
    });

    test('should return null and show toast when sign in fails', () async {
      // Arrange
      when(() => mockAuth.signInWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      )).thenAnswer((_) async => throw FirebaseAuthException(code: 'user-not-found', message: 'User not found'));

      // Act
      final result = await authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Assert
      expect(result, isNull);
      verify(() => mockToast.error(any())).called(1);
    });
  });

  group('AuthService - requestEmailOtp', () {
    const email = 'test@example.com';

    test('should return true when OTP request is successful', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable(any()))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({}));

      // Act
      final result = await authService.requestEmailOtp(email: email);

      // Assert
      expect(result, isTrue);
      verify(() => mockFunctions.httpsCallable('requestEmailOtp')).called(1);
      verify(() => mockCallable.call({'email': email})).called(1);
    });

    test('should throw error when email is empty', () async {
      expect(
        () => authService.requestEmailOtp(email: ''),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });

    test('should throw error when email is invalid', () async {
      expect(
        () => authService.requestEmailOtp(email: 'invalid-email'),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });

    test('should rethrow error when callable fails', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable(any()))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenThrow(FirebaseFunctionsException(message: 'Error', code: 'error'));

      // Act & Assert
      expect(
        () => authService.requestEmailOtp(email: email),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });
  });

  group('AuthService - verifyEmailOtp', () {
    const email = 'test@example.com';
    const code = '123456';
    const customToken = 'mock-custom-token';

    test('should return UserCredential when verification is successful', () async {
      // Arrange
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();
      when(() => mockCredential.user).thenReturn(mockUser);
      
      when(() => mockFunctions.httpsCallable('verifyEmailOtp'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({'customToken': customToken}));
      when(() => mockAuth.signInWithCustomToken(customToken))
          .thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.verifyEmailOtp(
        email: email,
        code: code,
        isSignUp: false,
      );

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockFunctions.httpsCallable('verifyEmailOtp')).called(1);
      verify(() => mockCallable.call(any(that: containsPair('code', code)))).called(1);
      verify(() => mockAuth.signInWithCustomToken(customToken)).called(1);
    });

    test('should handle sign-up with display name and referral code', () async {
      // Arrange
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();
      when(() => mockCredential.user).thenReturn(mockUser);
      when(() => mockUser.updateDisplayName(any())).thenAnswer((_) async => {});

      when(() => mockFunctions.httpsCallable('verifyEmailOtp'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({'customToken': customToken}));
      when(() => mockAuth.signInWithCustomToken(customToken))
          .thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.verifyEmailOtp(
        email: email,
        code: code,
        displayName: 'Test User',
        referralCode: 'REF123',
        isSignUp: true,
      );

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockCallable.call(any(that: allOf([
        containsPair('isSignUp', true),
        containsPair('displayName', 'Test User'),
        containsPair('inviteCode', 'REF123'),
      ])))).called(1);
      verify(() => mockUser.updateDisplayName('Test User')).called(1);
    });

    test('should throw error for invalid input', () async {
      // Empty email
      expect(
        () => authService.verifyEmailOtp(email: '', code: code, isSignUp: true),
        throwsA(predicate((e) => e is FirebaseFunctionsException && e.message == 'Email cannot be empty.')),
      );

      // Invalid code (not 6 digits)
      expect(
        () => authService.verifyEmailOtp(email: email, code: '123', isSignUp: true),
        throwsA(predicate((e) => e is FirebaseFunctionsException && e.message == 'Verification code must be 6 digits.')),
      );
    });

    test('should rethrow error when callable fails', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable('verifyEmailOtp'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenThrow(FirebaseFunctionsException(message: 'Invalid code', code: 'invalid-argument'));

      // Act & Assert
      expect(
        () => authService.verifyEmailOtp(email: email, code: code, isSignUp: false),
        throwsA(isA<FirebaseFunctionsException>()),
      );
    });

    test('should rethrow error when sign in with custom token fails', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable('verifyEmailOtp'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({'customToken': customToken}));
      when(() => mockAuth.signInWithCustomToken(customToken))
          .thenAnswer((_) async => throw FirebaseAuthException(code: 'invalid-custom-token', message: 'Invalid token'));

      // Act & Assert
      expect(
        () => authService.verifyEmailOtp(email: email, code: code, isSignUp: false),
        throwsA(isA<FirebaseAuthException>()),
      );
    });
  });

  group('AuthService - signInWithGoogle', () {
    test('should return UserCredential when sign in is successful', () async {
      // Arrange
      final mockGoogleUser = MockGoogleSignInAccount();
      final mockGoogleAuth = MockGoogleSignInAuthentication();
      final mockCredential = MockUserCredential();

      when(() => mockGoogleSignIn.signIn()).thenAnswer((_) async => mockGoogleUser);
      when(() => mockGoogleUser.email).thenReturn('test@example.com');
      when(() => mockGoogleUser.authentication).thenAnswer((_) async => mockGoogleAuth);
      when(() => mockGoogleAuth.accessToken).thenReturn('access-token');
      when(() => mockGoogleAuth.idToken).thenReturn('id-token');
      when(() => mockAuth.signInWithCredential(any())).thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.signInWithGoogle();

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockGoogleSignIn.signIn()).called(1);
      verify(() => mockAuth.signInWithCredential(any())).called(1);
    });

    test('should return null when user cancels', () async {
      // Arrange
      when(() => mockGoogleSignIn.signIn()).thenAnswer((_) async => null);

      // Act
      final result = await authService.signInWithGoogle();

      // Assert
      expect(result, isNull);
    });
  });

  group('AuthService - signOut', () {
    test('should call signOut on all services', () async {
      // Arrange
      when(() => mockAuth.signOut()).thenAnswer((_) async => {});
      when(() => mockGoogleSignIn.signOut()).thenAnswer((_) async => null);
      when(() => mockAuth.currentUser).thenReturn(null);

      // Act
      Get.testMode = true;
      await authService.signOut();
      await Future.delayed(Duration(milliseconds: 100));

      // Assert
      verify(() => mockAuth.signOut()).called(1);
      verify(() => mockGoogleSignIn.signOut()).called(1);
    });
  });

  group('AuthService - checkEmailExists', () {
    const email = 'test@example.com';

    test('should return true when email exists', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable('checkEmailExists'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({'exists': true}));

      // Act
      final result = await authService.checkEmailExists(email);

      // Assert
      expect(result, isTrue);
      verify(() => mockFunctions.httpsCallable('checkEmailExists')).called(1);
    });

    test('should return false when email does not exist', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable('checkEmailExists'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenAnswer((_) async => MockHttpsCallableResult({'exists': false}));

      // Act
      final result = await authService.checkEmailExists(email);

      // Assert
      expect(result, isFalse);
    });

    test('should return false on error', () async {
      // Arrange
      when(() => mockFunctions.httpsCallable('checkEmailExists'))
          .thenReturn(mockCallable);
      when(() => mockCallable.call(any()))
          .thenThrow(Exception('Error'));

      // Act
      final result = await authService.checkEmailExists(email);

      // Assert
      expect(result, isFalse);
    });
  });

  group('AuthService - signInSilently', () {
    test('should return UserCredential when silent sign-in is successful', () async {
      // Arrange
      final mockGoogleUser = MockGoogleSignInAccount();
      final mockGoogleAuth = MockGoogleSignInAuthentication();
      final mockCredential = MockUserCredential();

      when(() => mockGoogleSignIn.signInSilently()).thenAnswer((_) async => mockGoogleUser);
      when(() => mockGoogleUser.authentication).thenAnswer((_) async => mockGoogleAuth);
      when(() => mockGoogleAuth.accessToken).thenReturn('access-token');
      when(() => mockGoogleAuth.idToken).thenReturn('id-token');
      when(() => mockAuth.signInWithCredential(any())).thenAnswer((_) async => mockCredential);

      // Act
      final result = await authService.signInSilently();

      // Assert
      expect(result, equals(mockCredential));
      verify(() => mockGoogleSignIn.signInSilently()).called(1);
      verify(() => mockAuth.signInWithCredential(any())).called(1);
    });

    test('should return null when silent sign-in is cancelled or not available', () async {
      // Arrange
      when(() => mockGoogleSignIn.signInSilently()).thenAnswer((_) async => null);

      // Act
      final result = await authService.signInSilently();

      // Assert
      expect(result, isNull);
      verify(() => mockGoogleSignIn.signInSilently()).called(1);
    });

    test('should return null on error', () async {
      // Arrange
      when(() => mockGoogleSignIn.signInSilently()).thenThrow(Exception('Error'));

      // Act
      final result = await authService.signInSilently();

      // Assert
      expect(result, isNull);
    });
  });
}

class MockHttpsCallableResult extends Mock implements HttpsCallableResult {
  final dynamic _data;
  MockHttpsCallableResult(this._data);
  @override
  dynamic get data => _data;
}
