import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/controllers/auto_refresh_controller.dart';
import 'package:fantasy_league/controllers/league_table_controller.dart';
import 'package:fantasy_league/controllers/weekly_performance_controller.dart';
import '../../mocks.dart';

void main() {
  late AutoRefreshController controller;
  late MockLeagueTableController mockLeagueTable;
  late MockWeeklyPerformanceController mockWeeklyPerformance;

  setUp(() {
    mockLeagueTable = MockLeagueTableController();
    mockWeeklyPerformance = MockWeeklyPerformanceController();

    // Register mocks in GetX
    Get.put<LeagueTableController>(mockLeagueTable);
    Get.put<WeeklyPerformanceController>(mockWeeklyPerformance);

    controller = Get.put(AutoRefreshController());
  });

  tearDown(() {
    Get.reset();
  });

  group('AutoRefreshController Initialization', () {
    test('test_should_be_in_idle_state_when_initialized', () {
      expect(controller.isRefreshingLeagueTable.value, isFalse);
      expect(controller.isRefreshingFantasyRankings.value, isFalse);
      expect(controller.lastRefreshTime.value, isEmpty);
    });
  });

  group('AutoRefreshController Logic', () {
    test('test_should_call_both_sub_controllers_when_manualRefresh_triggered', () async {
      when(() => mockLeagueTable.refreshLeagueTable()).thenAnswer((_) async {});
      when(() => mockWeeklyPerformance.loadCurrentGameweek()).thenAnswer((_) async {});

      await controller.manualRefresh();

      verify(() => mockLeagueTable.refreshLeagueTable()).called(1);
      verify(() => mockWeeklyPerformance.loadCurrentGameweek()).called(1);
    });

    test('test_should_update_lastRefreshTime_to_non_empty_when_refresh_finishes', () async {
      when(() => mockLeagueTable.refreshLeagueTable()).thenAnswer((_) async {});
      when(() => mockWeeklyPerformance.loadCurrentGameweek()).thenAnswer((_) async {});

      await controller.manualRefresh();

      expect(controller.lastRefreshTime.value, isNotEmpty);
    });

    test('test_should_handle_gracefully_when_sub_controller_fails', () async {
      when(() => mockLeagueTable.refreshLeagueTable()).thenThrow(Exception('API Error'));
      when(() => mockWeeklyPerformance.loadCurrentGameweek()).thenAnswer((_) async {});

      await controller.manualRefresh();

      // Ensure it doesn't crash and still finishes the other task
      verify(() => mockWeeklyPerformance.loadCurrentGameweek()).called(1);
      expect(controller.isRefreshingLeagueTable.value, isFalse);
    });
  });

  group('AutoRefreshController Concurrency', () {
    test('test_should_ignore_duplicate_triggers_when_refresh_in_progress', () async {
      final completer = Completer<void>();
      when(() => mockLeagueTable.refreshLeagueTable()).thenAnswer((_) => completer.future);
      when(() => mockWeeklyPerformance.loadCurrentGameweek()).thenAnswer((_) async {});

      // Launch the first refresh (will hang on completer)
      final firstCall = controller.manualRefresh();
      
      // Attempt a second refresh immediately
      final secondCall = controller.manualRefresh();

      completer.complete();
      await Future.wait([firstCall, secondCall]);

      // Sub-controllers should ONLY be called once because of the guards
      verify(() => mockLeagueTable.refreshLeagueTable()).called(1);
      verify(() => mockWeeklyPerformance.loadCurrentGameweek()).called(1);
    });
  });

  group('AutoRefreshController Status', () {
    test('test_should_return_correct_metadata_when_getRefreshStatus_called', () {
      controller.lastRefreshTime.value = '2023-10-27T10:00:00Z';
      controller.isRefreshingLeagueTable.value = true;

      final status = controller.getRefreshStatus();

      expect(status['lastRefresh'], '2023-10-27T10:00:00Z');
      expect(status['isRefreshingLeagueTable'], isTrue);
    });
  });
}
