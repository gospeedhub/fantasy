import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/screens/landing/landing_page_screen.dart';
import 'package:fantasy_league/routes/app_router.dart';
import 'package:fantasy_league/services/deep_link_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../mocks.dart';

void main() {
  late MockDeepLinkService mockDeepLinkService;

  setUp(() {
    Animate.restartOnHotReload = true;
    mockDeepLinkService = MockDeepLinkService();
    // Register dependency for Get.find<DeepLinkService>() in LandingPageScreen
    Get.put<DeepLinkService>(mockDeepLinkService);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const LandingPageScreen()),
        GetPage(name: AppRoutes.login, page: () => const Scaffold(body: Text('Login Screen'))),
        GetPage(name: AppRoutes.register, page: () => const Scaffold(body: Text('Register Screen'))),
      ],
    );
  }

  testWidgets('LandingPageScreen Mobile Navigation Test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump(const Duration(seconds: 1));

    // Tap menu button
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // Verify and tap Login in menu
    // We expect the text to be visible now in the popup menu
    final loginFinder = find.text('Login');
    
    // Tap the last one (the popup menu item)
    await tester.tap(loginFinder.last);
    
    // Multiple pumps to ensure transition
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(find.text('Login Screen', skipOffstage: false), findsOneWidget);
  });

  testWidgets('LandingPageScreen Desktop Navigation Test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump(const Duration(seconds: 1));

    final navbarLogin = find.text('Login');
    expect(navbarLogin, findsWidgets);
    
    await tester.tap(navbarLogin.first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('Login Screen', skipOffstage: false), findsOneWidget);
  });
}
