import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/screens/auth/login_screen.dart';
import 'package:fantasy_league/widgets/custom_textfield.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/toast_service.dart';
import 'package:fantasy_league/services/state_clear_service.dart';
import 'package:fantasy_league/controllers/referral_controller.dart';
import 'package:fantasy_league/services/deep_link_service.dart';
import '../../mocks.dart';

void main() {
  late MockAuthService mockAuthService;
  late MockToastService mockToastService;
  late MockStateClearService mockStateClearService;
  late MockReferralController mockReferralController;
  late MockDeepLinkService mockDeepLinkService;

  setUp(() {
    Get.testMode = true;
    mockAuthService = MockAuthService();
    mockToastService = MockToastService();
    mockStateClearService = MockStateClearService();
    mockReferralController = MockReferralController();
    mockDeepLinkService = MockDeepLinkService();

    // Register mocks in GetX
    Get.put<StateClearService>(mockStateClearService);
    Get.put<ToastService>(mockToastService);
    // AuthService is put by LoginScreen itself, but we want to control it.
    // However, LoginScreen does Get.put(AuthService(...)) which might overwrite.
    // Let's use Get.put with permanent: true or tag if needed, but LoginScreen uses a simple Get.put.
    // Best is to put it BEFORE and see if LoginScreen respects it or we can just let it put but we need to inject the mocks into its constructor.
    // Wait! LoginScreen uses:
    // final AuthService _authService = Get.put(AuthService(
    //   stateClearService: Get.find<StateClearService>(),
    //   toastService: Get.find<ToastService>(),
    // ));
    // So if we have StateClearService and ToastService in Get, it will use them.
    // But we also want to mock AuthService methods if possible.
    // If we put MockAuthService, Get.put in LoginScreen might return the existing one if we handle it right.
    Get.put<AuthService>(mockAuthService);
    Get.put<ReferralController>(mockReferralController);
    Get.put<DeepLinkService>(mockDeepLinkService);

    Get.put<DeepLinkService>(mockDeepLinkService);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/login',
      getPages: [
        GetPage(name: '/login', page: () => const LoginScreen()),
        GetPage(name: '/home', page: () => const Scaffold(body: Text('Home Page'))),
      ],
    );
  }

  group('LoginScreen Widget Tests', () {
    testWidgets('should display empty form initially', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump(); // Use pump instead of pumpAndSettle to avoid timeouts

      expect(find.text('Welcome Back!'), findsOneWidget);
      expect(find.byType(CustomTextField), findsNWidgets(2)); 
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('should show error when email is empty and sign in is pressed', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      final signInButton = find.byKey(const Key('login_signin_button'));
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your email'), findsOneWidget);
    });

    testWidgets('should show error when password is empty and sign in is pressed', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'test@example.com');
      
      final signInButton = find.byKey(const Key('login_signin_button'));
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('should show error when sign in fails with wrong password', (WidgetTester tester) async {
      when(() => mockAuthService.signInWithEmailAndPassword(
        email: 'test@example.com',
        password: 'wrongpassword',
      )).thenThrow(FirebaseAuthException(code: 'wrong-password', message: 'Wrong password.'));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'wrongpassword');
      
      final signInButton = find.byKey(const Key('login_signin_button'));
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Wrong password provided.'), findsOneWidget);
    });

    testWidgets('should navigate to home on successful sign in', (WidgetTester tester) async {
      final mockUserCredential = MockUserCredential();
      final mockUser = MockUser();
      when(() => mockUserCredential.user).thenReturn(mockUser);
      when(() => mockUser.email).thenReturn('test@example.com');

      when(() => mockAuthService.signInWithEmailAndPassword(
        email: 'test@example.com',
        password: 'password123',
      )).thenAnswer((_) async => mockUserCredential);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'password123');
      
      final signInButton = find.byKey(const Key('login_signin_button'));
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      verify(() => mockAuthService.signInWithEmailAndPassword(
        email: 'test@example.com',
        password: 'password123',
      )).called(1);
      
      // Verify navigation to home
      expect(find.text('Home Page'), findsOneWidget);
    });
  });
}
