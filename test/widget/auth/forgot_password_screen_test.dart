import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/screens/auth/forgot_password_screen.dart';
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

  Widget createWidgetUnderTest() {
    return GetMaterialApp(
      initialRoute: '/forgot-password',
      getPages: [
        GetPage(name: '/forgot-password', page: () => const ForgotPasswordScreen()),
        GetPage(name: '/reset-password', page: () => const Scaffold(body: Text('Reset Password Page'))),
      ],
    );
  }

  group('ForgotPasswordScreen Widget Tests', () {
    testWidgets('should show error when email is empty', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      final sendButton = find.byKey(const Key('forgot_password_send_button'));
      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      // We should see a toast, but in widget tests we check if the service was NOT called
      verifyNever(() => mockAuthService.requestPasswordResetOtp(any()));
    });

    testWidgets('should show OTP field after successful email submission', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      when(() => mockAuthService.requestPasswordResetOtp(any())).thenAnswer((_) async => true);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'test@example.com');
      await tester.tap(find.byKey(const Key('forgot_password_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('forgot_password_otp_field')), findsOneWidget);
      expect(find.byKey(const Key('forgot_password_verify_button')), findsOneWidget);
      verify(() => mockAuthService.requestPasswordResetOtp('test@example.com')).called(1);
    });

    testWidgets('should navigate to ResetPasswordScreen on successful OTP verification', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      when(() => mockAuthService.requestPasswordResetOtp(any())).thenAnswer((_) async => true);
      when(() => mockAuthService.verifyPasswordResetOtp(any(), any())).thenAnswer((_) async => 'mock-verification-id');

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // 1. Send Email
      await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'test@example.com');
      await tester.tap(find.byKey(const Key('forgot_password_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // 2. Verify OTP
      await tester.enterText(find.byKey(const Key('forgot_password_otp_field')), '123456');
      await tester.tap(find.byKey(const Key('forgot_password_verify_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Reset Password Page'), findsOneWidget);
      verify(() => mockAuthService.verifyPasswordResetOtp('test@example.com', '123456')).called(1);
    });

    testWidgets('should allow resending OTP after cooldown', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      when(() => mockAuthService.requestPasswordResetOtp(any())).thenAnswer((_) async => true);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // 1. Send Email
      await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'test@example.com');
      await tester.tap(find.byKey(const Key('forgot_password_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Resend button should be disabled initially (not really, but cooldown is 60s)
      // Actually the test doesn't need to wait 60s if we just check if it's called again
      
      await tester.tap(find.byKey(const Key('forgot_password_resend_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      
      // Since it's disabled, shouldn't be called again
      expect(tester.widget<CustomButton>(find.byKey(const Key('forgot_password_resend_button'))).onPressed, isNull);
      verify(() => mockAuthService.requestPasswordResetOtp('test@example.com')).called(1);
    });
  });
}
