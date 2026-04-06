import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fantasy_league/widgets/auth_wrapper.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/app_launch_service.dart';
import 'package:fantasy_league/services/deep_link_service.dart';
import 'package:fantasy_league/screens/auth/login_screen.dart';
import 'package:fantasy_league/routes/app_router.dart';
import '../mocks.dart';

class MockUser extends Mock implements User {}

class MockGetStorageForLaunch extends Mock implements GetStorage {}

void main() {
  late MockAuthService mockAuthService;
  late MockDeepLinkService mockDeepLinkService;
  late AppLaunchService appLaunchService;
  late MockGetStorageForLaunch mockStorage;

  setUp(() {
    Get.testMode = false;
    mockAuthService = MockAuthService();
    mockDeepLinkService = MockDeepLinkService();
    mockStorage = MockGetStorageForLaunch();

    when(() => mockStorage.read(any())).thenReturn(null);

    appLaunchService = AppLaunchService(storage: mockStorage);
    Get.put<DeepLinkService>(mockDeepLinkService, permanent: true);
    Get.put<AppLaunchService>(appLaunchService, permanent: true);
    Get.put<AuthService>(mockAuthService, permanent: true);

    // Default: signed-out gate
    mockAuthService.firestoreUserGate.value = FirestoreUserGate.loggedOut();
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const AuthWrapper()),
        GetPage(
          name: AppRoutes.home,
          page: () => const Scaffold(body: Text('Home Screen')),
        ),
        GetPage(
          name: AppRoutes.tutorialOnboarding,
          page: () => const Scaffold(body: Text('Tutorial Screen')),
        ),
        GetPage(
          name: '/login',
          page: () => const Scaffold(body: Text('Login Screen')),
        ),
      ],
    );
  }

  testWidgets('AuthWrapper shows Login screen when user is null', (tester) async {
    mockAuthService.user.value = null;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('AuthWrapper navigates to Home when profile ready and onboarding done',
      (tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');

    mockAuthService.user.value = mockUser;
    mockAuthService.firestoreUserGate.value = const FirestoreUserGate(
      isLoading: false,
      hasUserDoc: true,
      hasReferralProfile: true,
      onboardingExplicitlyIncomplete: false,
    );

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Home Screen'), findsOneWidget);
  });

  testWidgets('AuthWrapper shows loading while Firestore profile loads', (tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');

    mockAuthService.user.value = mockUser;
    mockAuthService.firestoreUserGate.value = FirestoreUserGate.loading();

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump();

    expect(find.text('Loading your profile...'), findsOneWidget);
  });

  testWidgets('AuthWrapper opens tutorial when onboardingCompleted is false', (tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');

    mockAuthService.user.value = mockUser;
    mockAuthService.firestoreUserGate.value = const FirestoreUserGate(
      isLoading: false,
      hasUserDoc: true,
      hasReferralProfile: true,
      onboardingExplicitlyIncomplete: true,
    );

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Tutorial Screen'), findsOneWidget);
  });
}
