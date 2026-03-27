import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fantasy_league/widgets/auth_wrapper.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/routes/app_router.dart';

class MockAuthService extends Mock implements AuthService {}
class MockUser extends Mock implements User {}

void main() {
  late MockAuthService mockAuthService;
  late Rx<User?> rxUser;
  late RxBool rxIsLoggingOut;
  late RxBool rxIsRegistrationInProgress;

  setUp(() {
    Get.testMode = true;
    mockAuthService = MockAuthService();
    rxUser = Rx<User?>(null);
    rxIsLoggingOut = false.obs;
    rxIsRegistrationInProgress = false.obs;

    when(() => mockAuthService.user).thenReturn(rxUser);
    when(() => mockAuthService.isLoggingOut).thenReturn(rxIsLoggingOut);
    when(() => mockAuthService.isRegistrationInProgress).thenReturn(rxIsRegistrationInProgress);

    Get.put<AuthService>(mockAuthService);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const AuthWrapper()),
        GetPage(name: AppRoutes.home, page: () => const Scaffold(body: Text('Home Screen'))),
        GetPage(name: '/login', page: () => const Scaffold(body: Text('Login Screen'))),
      ],
    );
  }

  testWidgets('AuthWrapper shows Login screen when user is null', (WidgetTester tester) async {
    rxUser.value = null;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('Login Screen'), findsOneWidget);
  });

  testWidgets('AuthWrapper navigates to Home when user is logged in and registration is NOT in progress', (WidgetTester tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');
    
    rxUser.value = mockUser;
    rxIsRegistrationInProgress.value = false;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump(); // Start navigation timer
    await tester.pumpAndSettle(); // Complete navigation

    expect(find.text('Home Screen'), findsOneWidget);
  });

  testWidgets('AuthWrapper does NOT navigate to Home when registration IS in progress', (WidgetTester tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');
    
    rxUser.value = mockUser;
    rxIsRegistrationInProgress.value = true;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Should stay on AuthWrapper's loading/scaffold state or fallback
    // Based on the code, it should NOT trigger Get.offAllNamed(AppRoutes.home)
    expect(find.text('Home Screen'), findsNothing);
    expect(find.text('Setting up your experience...'), findsOneWidget);
  });

  testWidgets('AuthWrapper navigates to Home after registration completes', (WidgetTester tester) async {
    final mockUser = MockUser();
    when(() => mockUser.uid).thenReturn('test-uid');
    when(() => mockUser.email).thenReturn('test@example.com');
    
    rxUser.value = mockUser;
    rxIsRegistrationInProgress.value = true;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump();
    expect(find.text('Setting up your experience...'), findsOneWidget);
    expect(find.text('Home Screen'), findsNothing);

    // Simulate registration completion
    rxIsRegistrationInProgress.value = false;
    await tester.pump(); // Trigger Obx
    await tester.pump(); // Start navigation timer
    await tester.pumpAndSettle(); // Complete navigation

    expect(find.text('Home Screen'), findsOneWidget);
  });
}
