import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'package:fantasy_league/services/api_service.dart';
import 'package:fantasy_league/services/auth_service.dart';
import '../../mocks.dart';

void main() {
  late FixturesController controller;
  late MockApiService mockApiService;
  late MockAuthService mockAuthService;

  setUp(() {
    mockApiService = MockApiService();
    mockAuthService = MockAuthService();

    Get.put<ApiService>(mockApiService);
    Get.put<AuthService>(mockAuthService);

    // Default auth state: logged out
    mockAuthService.user.value = null;

    controller = Get.put(FixturesController());
  });

  tearDown(() {
    Get.reset();
  });

  group('FixturesController - Initialization', () {
    test('should wait for authentication if user is null on init', () {
      expect(controller.upcomingFixtures, isEmpty);
      verifyNever(() => mockApiService.getUpcomingFixtures(limit: any(named: 'limit')));
    });

    test('should load fixtures if user is already authenticated on init', () async {
      Get.reset(); 
      final mockApi = MockApiService();
      final mockAuth = MockAuthService();
      final authenticatedUser = MockUser();
      
      Get.put<ApiService>(mockApi);
      Get.put<AuthService>(mockAuth);
      
      mockAuth.user.value = authenticatedUser;
      when(() => mockApi.getUpcomingFixtures(limit: any(named: 'limit')))

          .thenAnswer((_) async => []);

      debugPrint('[INFO] FixturesController: Testing initialization with already authenticated user');
      controller = Get.put(FixturesController(), permanent: true);
      
      // Wait for the 200ms delay in controller
      await Future.delayed(const Duration(milliseconds: 500));
      
      verify(() => mockApi.getUpcomingFixtures(limit: any(named: 'limit'))).called(1);
    });
  });

  group('FixturesController - loadUpcomingFixtures', () {
    test('should update upcomingFixtures on success', () async {
      final mockFixtures = [
        {'id': 1, 'kickoff': '2026-03-24T20:00:00Z', 'homeTeam': 'Arsenal', 'awayTeam': 'Chelsea'},
      ];

      when(() => mockApiService.getUpcomingFixtures(limit: 3))
          .thenAnswer((_) async => mockFixtures);

      await controller.loadUpcomingFixtures(limit: 3);

      expect(controller.upcomingFixtures, equals(mockFixtures));
      expect(controller.isLoading.value, false);
      expect(controller.errorMessage.value, isEmpty);
    });

    test('should set errorMessage on failure', () async {
      when(() => mockApiService.getUpcomingFixtures(limit: 3))
          .thenThrow(Exception('Network Error'));

      await controller.loadUpcomingFixtures(limit: 3);

      expect(controller.upcomingFixtures, isEmpty);
      expect(controller.isLoading.value, false);
      expect(controller.errorMessage.value, contains('Network Error'));
    });
  });

  group('FixturesController - formatKickoffTime', () {
    test('should format Today correctly', () {
      final now = DateTime.now();
      final kickoff = DateTime(now.year, now.month, now.day, 20, 0).toUtc().toIso8601String();
      
      final formatted = controller.formatKickoffTime(kickoff);
      
      expect(formatted, contains('Today 20:00'));
    });

    test('should return Live for past/started matches', () {
      final past = DateTime.now().subtract(const Duration(hours: 1)).toUtc().toIso8601String();
      
      final formatted = controller.formatKickoffTime(past);
      
      expect(formatted, 'Live');
    });
  });

  group('FixturesController - isPredictionLocked', () {
    test('should return true if match starts in less than 5 minutes', () {
      final startsIn2Min = DateTime.now().add(const Duration(minutes: 2)).toUtc().toIso8601String();
      
      expect(controller.isPredictionLocked({'kickoff': startsIn2Min}), true);
    });

    test('should return false if match starts in more than 5 minutes', () {
      final startsIn10Min = DateTime.now().add(const Duration(minutes: 10)).toUtc().toIso8601String();
      
      expect(controller.isPredictionLocked({'kickoff': startsIn10Min}), false);
    });

    test('boundary: should lock prediction exactly 5 minutes before kickoff', () {
      final lockBoundary = DateTime.now().add(const Duration(minutes: 5, seconds: 1)).toUtc().toIso8601String();
      expect(controller.isPredictionLocked({'kickoff': lockBoundary}), false);
      
      final lockBoundaryExact = DateTime.now().add(const Duration(minutes: 4, seconds: 59)).toUtc().toIso8601String();
      expect(controller.isPredictionLocked({'kickoff': lockBoundaryExact}), true);
    });
  });
}
