import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/screens/splash/splash_screen.dart';
import 'package:fantasy_league/services/app_launch_service.dart';
import 'package:fantasy_league/routes/app_router.dart';

void main() {
  late MockAppLaunchService mockAppLaunchService;

  setUp(() {
    mockAppLaunchService = MockAppLaunchService();
    Get.put<AppLaunchService>(mockAppLaunchService);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const SplashScreen()),
        GetPage(name: '/onboarding', page: () => const Scaffold(body: Text('Onboarding'))),
        GetPage(name: AppRoutes.auth, page: () => const Scaffold(body: Text('Auth'))),
      ],
    );
  }

  testWidgets('SplashScreen should display logo and navigate to onboarding for first launch', (WidgetTester tester) async {
    // Setup mock behavior for first launch
    when(() => mockAppLaunchService.getNextRoute()).thenReturn('/onboarding');

    await tester.pumpWidget(createWidgetUnderTest());

    // Verify logo or some branding element (assuming it's there based on code analysis)
    // Since it uses an image, we can look for it
    expect(find.byType(Image), findsWidgets);

    // Wait for the animation/timer (SplashScreen uses 3 seconds)
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // Verify navigation
    expect(find.text('Onboarding'), findsOneWidget);
  });

  testWidgets('SplashScreen should navigate to auth for returning user', (WidgetTester tester) async {
    // Setup mock behavior for returning user
    when(() => mockAppLaunchService.getNextRoute()).thenReturn(AppRoutes.auth);

    await tester.pumpWidget(createWidgetUnderTest());

    // Wait for the timer
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // Verify navigation
    expect(find.text('Auth'), findsOneWidget);
  });
}

class MockAppLaunchService extends GetxService with Mock implements AppLaunchService {}
