import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/services/app_launch_service.dart';
import 'package:fantasy_league/routes/app_router.dart';
import '../../mocks.dart';

void main() {
  late AppLaunchService appLaunchService;
  late MockGetStorage mockStorage;

  setUp(() {
    mockStorage = MockGetStorage();
    // Default mock behavior - avoid any() to prevent conflicts
    when(() => mockStorage.write(any(), any())).thenAnswer((_) async {});
    
    appLaunchService = AppLaunchService(storage: mockStorage);
  });

  group('AppLaunchService Unit Tests', () {
    test('initial state should be first launch and onboarding not completed by default', () {
      expect(appLaunchService.isFirstLaunch.value, true);
      expect(appLaunchService.hasCompletedOnboarding.value, false);
    });

    test('should load launch state from storage on initialization', () {
      // Use any() to be absolutely sure we catch the call
      when(() => mockStorage.read(any())).thenAnswer((invocation) {
        final key = invocation.positionalArguments[0] as String;
        if (key == AppLaunchService.isFirstLaunchKey) return false;
        if (key == AppLaunchService.hasCompletedOnboardingKey) return true;
        return null;
      });

      // We need to trigger onInit manually in unit tests
      final service = AppLaunchService(storage: mockStorage);
      service.onInit();
      
      expect(service.isFirstLaunch.value, isFalse);
      expect(service.hasCompletedOnboarding.value, true);
    });

    test('markFirstLaunchComplete should update state and storage', () async {
      appLaunchService.markFirstLaunchComplete();

      expect(appLaunchService.isFirstLaunch.value, false);
      verify(() => mockStorage.write('is_first_launch', false)).called(1);
    });

    test('markOnboardingComplete should update state and storage', () async {
      appLaunchService.markOnboardingComplete();

      expect(appLaunchService.hasCompletedOnboarding.value, true);
      verify(() => mockStorage.write('has_completed_onboarding', true)).called(1);
    });

    test('resetToFirstLaunch should reset both state and storage', () async {
      // Set to non-first launch state first
      appLaunchService.markFirstLaunchComplete();
      appLaunchService.markOnboardingComplete();

      appLaunchService.resetToFirstLaunch();

      expect(appLaunchService.isFirstLaunch.value, true);
      expect(appLaunchService.hasCompletedOnboarding.value, false);
      verify(() => mockStorage.write('is_first_launch', true)).called(1);
      verify(() => mockStorage.write('has_completed_onboarding', false)).called(1);
    });

    group('getNextRoute logic', () {
      test('should return /onboarding if first launch', () {
        appLaunchService.isFirstLaunch.value = true;
        expect(appLaunchService.getNextRoute(), '/onboarding');
      });

      test('should return /onboarding if onboarding not completed', () {
        appLaunchService.isFirstLaunch.value = false;
        appLaunchService.hasCompletedOnboarding.value = false;
        expect(appLaunchService.getNextRoute(), '/onboarding');
      });

      test('should return AppRoutes.auth if onboarding is completed', () {
        appLaunchService.isFirstLaunch.value = false;
        appLaunchService.hasCompletedOnboarding.value = true;
        expect(appLaunchService.getNextRoute(), AppRoutes.auth);
      });
    });

    test('shouldShowOnboarding should be true if first launch or onboarding not completed', () {
      appLaunchService.isFirstLaunch.value = true;
      expect(appLaunchService.shouldShowOnboarding, true);

      appLaunchService.isFirstLaunch.value = false;
      appLaunchService.hasCompletedOnboarding.value = false;
      expect(appLaunchService.shouldShowOnboarding, true);

      appLaunchService.hasCompletedOnboarding.value = true;
      expect(appLaunchService.shouldShowOnboarding, false);
    });
  });
}
