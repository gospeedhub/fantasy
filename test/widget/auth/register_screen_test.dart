import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/screens/auth/register_screen.dart';
import 'package:fantasy_league/widgets/custom_button.dart';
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
    mockAuthService = MockAuthService();
    mockToastService = MockToastService();
    mockStateClearService = MockStateClearService();
    mockReferralController = MockReferralController();
    mockDeepLinkService = MockDeepLinkService();

    // Default state is already set in MockAuthService and MockReferralController

    // Register dependencies in GetX
    Get.testMode = true;
    Get.reset();
    Get.put<AuthService>(mockAuthService);
    Get.put<ToastService>(mockToastService);
    Get.put<StateClearService>(mockStateClearService);
    Get.put<ReferralController>(mockReferralController);
    Get.put<DeepLinkService>(mockDeepLinkService);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/register',
      getPages: [
        GetPage(name: '/register', page: () => const RegisterScreen()),
        GetPage(name: '/home', page: () => const Scaffold(body: Text('Home Page'))),
        GetPage(
          name: '/tutorial',
          page: () {
            // Mock tutorial gate that immediately calls the callback
            final args = Get.arguments as Map<String, dynamic>?;
            final callback = args?['onVideoCompleted'] as Function()?;
            if (callback != null) {
              callback();
            }
            return const Scaffold(body: Text('Mock Tutorial'));
          },
        ),
      ],
    );
  }

  group('RegisterScreen Widget Tests', () {
    testWidgets('should display empty form initially', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.byKey(const Key('register_name_field')), findsOneWidget);
      expect(find.byKey(const Key('register_email_field')), findsOneWidget);
      expect(find.byKey(const Key('register_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_confirm_password_field')), findsOneWidget);
      expect(find.byKey(const Key('register_is18_checkbox')), findsOneWidget);
      expect(find.byKey(const Key('register_button')), findsOneWidget);
    });

    testWidgets('should show error when name is empty', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      final checkbox = find.byKey(const Key('register_is18_checkbox'));
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final registerButtonFinder = find.byKey(const Key('register_button'));
      await tester.ensureVisible(registerButtonFinder);
      
      // Verify button is actually enabled
      final registerButton = tester.widget<CustomButton>(registerButtonFinder);
      expect(registerButton.onPressed, isNotNull, reason: 'Register button should be enabled after checking 18+');
      
      await tester.tap(registerButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your name'), findsOneWidget);
    });

    testWidgets('should show error when email is invalid', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Test User');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'invalid-email');
      
      final checkbox = find.byKey(const Key('register_is18_checkbox'));
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final registerButtonFinder = find.byKey(const Key('register_button'));
      await tester.ensureVisible(registerButtonFinder);
      await tester.tap(registerButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email'), findsOneWidget);
    });

    testWidgets('should show error when passwords do not match', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Test User');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'password123');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'password456');
      
      final checkbox = find.byKey(const Key('register_is18_checkbox'));
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final registerButtonFinder = find.byKey(const Key('register_button'));
      await tester.ensureVisible(registerButtonFinder);
      await tester.tap(registerButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('should not trigger signup when age requirement is not met', (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Test User');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'password123');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'password123');
      
      final registerButtonFinder = find.byKey(const Key('register_button'));
      await tester.ensureVisible(registerButtonFinder);
      
      // Button should be disabled
      final registerButton = tester.widget<CustomButton>(registerButtonFinder);
      expect(registerButton.onPressed, isNull, reason: 'Register button should be disabled if 18+ is not checked');
      
      await tester.tap(registerButtonFinder, warnIfMissed: false);
      await tester.pumpAndSettle();

      verifyNever(() => mockAuthService.signUpWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
        displayName: any(named: 'displayName'),
      ));
    });

    testWidgets('should navigate to home on successful registration', (WidgetTester tester) async {
      final mockUserCredential = MockUserCredential();
      final mockUser = MockUser();
      when(() => mockUserCredential.user).thenReturn(mockUser);
      when(() => mockUser.email).thenReturn('test@example.com');

      when(() => mockAuthService.checkEmailExists(any())).thenAnswer((_) async => false);
      when(() => mockAuthService.signUpWithEmailAndPassword(
        email: 'test@example.com',
        password: 'password123',
        displayName: 'Test User',
      )).thenAnswer((_) async => mockUserCredential);
      
      when(() => mockReferralController.registerWithReferral(
        displayName: any(named: 'displayName'),
        referralCode: any(named: 'referralCode'),
      )).thenAnswer((_) async => true);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('register_name_field')), 'Test User');
      await tester.enterText(find.byKey(const Key('register_email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('register_password_field')), 'password123');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'password123');
      
      final checkbox = find.byKey(const Key('register_is18_checkbox'));
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final registerButtonFinder = find.byKey(const Key('register_button'));
      await tester.ensureVisible(registerButtonFinder);
      await tester.tap(registerButtonFinder);
      await tester.pumpAndSettle();

      verify(() => mockAuthService.signUpWithEmailAndPassword(
        email: 'test@example.com',
        password: 'password123',
        displayName: 'Test User',
      )).called(1);
    });
  });
}
