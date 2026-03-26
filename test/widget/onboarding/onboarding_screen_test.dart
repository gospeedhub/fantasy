import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/screens/onboarding/onboarding_screen.dart';
import 'package:fantasy_league/services/app_launch_service.dart';
import 'package:fantasy_league/routes/app_router.dart';

void main() {
  late MockAppLaunchService mockAppLaunchService;

  setUp(() {
    mockAppLaunchService = MockAppLaunchService();
    Get.put<AppLaunchService>(mockAppLaunchService);

    // Default mocks
    when(() => mockAppLaunchService.markFirstLaunchComplete()).thenReturn(null);
    when(() => mockAppLaunchService.markOnboardingComplete()).thenReturn(null);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const OnboardingScreen()),
        GetPage(name: AppRoutes.register, page: () => const Scaffold(body: Text('Register'))),
      ],
    );
  }

  testWidgets('OnboardingScreen should transition through slides', (WidgetTester tester) async {
    // Increase viewport size
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createWidgetUnderTest());
    // Use pump instead of pumpAndSettle because of Lottie infinite animation
    await tester.pump(const Duration(milliseconds: 500)); 

    // First slide
    expect(find.text('Welcome to GoSpeed Hub'), findsOneWidget);

    // Tap Next
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600)); // PageView 400ms + buffer
    await tester.pump();

    // Verify second slide. 
    expect(find.text('Play, Score, Lead', skipOffstage: false), findsOneWidget);
    
    // Tap Next again
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    expect(find.text('Victory Awaits', skipOffstage: false), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Tap Get Started
    await tester.tap(find.text('Get Started'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    expect(find.text('Register'), findsOneWidget);
  });
}

class MockAppLaunchService extends GetxService with Mock implements AppLaunchService {}
