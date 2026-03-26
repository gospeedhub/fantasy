import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/screens/auth/reset_password_screen.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/widgets/custom_button.dart';
import '../../mocks.dart';

void main() {
  late MockAuthService mockAuthService;

  setUp(() {
    mockAuthService = MockAuthService();
    Get.put<AuthService>(mockAuthService);
    
    // Default state is already set in MockAuthService
  });

  tearDown(() {
    Get.reset();
  });

  Widget createWidgetUnderTest({String email = 'test@example.com'}) {
    return GetMaterialApp(
      initialRoute: '/initial',
      getPages: [
        GetPage(name: '/initial', page: () => const SizedBox.shrink()),
        GetPage(
          name: '/reset-password', 
          page: () => const ResetPasswordScreen(),
        ),
        GetPage(name: '/auth', page: () => const Scaffold(body: Text('Auth Page'))),
      ],
    );
  }

  group('ResetPasswordScreen Widget Tests', () {
    testWidgets('should show error when passwords are too short', (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidgetUnderTest());
      Get.toNamed('/reset-password', arguments: 'test@example.com');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byKey(const Key('reset_password_new_field')), '1235');
      await tester.enterText(find.byKey(const Key('reset_password_confirm_field')), '1235');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final resetButton = find.byKey(const Key('reset_password_button'));
      // Button should be disabled
      final CustomButton button = tester.widget(resetButton);
      expect(button.onPressed, isNull);
    });

    testWidgets('should show error when passwords do not match', (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidgetUnderTest());
      Get.toNamed('/reset-password', arguments: 'test@example.com');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byKey(const Key('reset_password_new_field')), 'password123');
      await tester.enterText(find.byKey(const Key('reset_password_confirm_field')), 'password124');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final resetButton = find.byKey(const Key('reset_password_button'));
      // Button should be disabled
      final CustomButton button = tester.widget(resetButton);
      expect(button.onPressed, isNull);
    });

    testWidgets('should navigate to auth on successful password reset', (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      when(() => mockAuthService.resetPasswordWithOtp(any(), any())).thenAnswer((_) async => true);

      await tester.pumpWidget(createWidgetUnderTest());
      Get.toNamed('/reset-password', arguments: 'test@example.com');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byKey(const Key('reset_password_new_field')), 'password123');
      await tester.enterText(find.byKey(const Key('reset_password_confirm_field')), 'password123');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final resetButton = find.byKey(const Key('reset_password_button'));
      expect(tester.widget<CustomButton>(resetButton).onPressed, isNotNull);
      
      await tester.tap(resetButton);
      await tester.pumpAndSettle();

      expect(find.text('Auth Page'), findsOneWidget);
      verify(() => mockAuthService.resetPasswordWithOtp('test@example.com', 'password123')).called(1);
    });
  });
}
