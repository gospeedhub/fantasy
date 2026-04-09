import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:fantasy_league/controllers/prediction_controller.dart';
import 'package:fantasy_league/services/prediction_service.dart';
import 'package:fantasy_league/models/prediction_model.dart';
import 'package:fantasy_league/models/premier_league_team_model.dart';

class MockPredictionService extends Mock implements PredictionService {}

void main() {
  late PredictionController controller;
  late MockPredictionService mockPredictionService;

  setUp(() {
    mockPredictionService = MockPredictionService();
    // Inject the mock service into GetX so the controller uses it
    Get.put<PredictionService>(mockPredictionService);
    controller = PredictionController();
  });

  tearDown(() {
    Get.delete<PredictionService>();
    Get.delete<PredictionController>();
  });

  group('PredictionController Loading Flags Configuration', () {
    test('Initial loading states are all false', () {
      expect(controller.isWeeklyLoading, false);
      expect(controller.isSeasonLoading, false);
      expect(controller.isMatchesLoading, false);
      expect(controller.isStatsLoading, false);
      expect(controller.isTeamsLoading, false);
      expect(controller.isLoading.value, false);
    });

    test(
        'loadAllPredictionData sets all granular flags to true, then back to false on success',
        () async {
      // Arrange
      when(() => mockPredictionService.getUpcomingMatchesForPrediction(
            filterWithin24Hours: any(named: 'filterWithin24Hours'),
          )).thenAnswer((_) async {
        // Delay to allow us to check the loading states while they are active
        await Future.delayed(const Duration(milliseconds: 50));
        return <Map<String, dynamic>>[];
      });

      when(() => mockPredictionService.getLeagueWeeklyMatchPredictions())
          .thenAnswer((_) async => <WeeklyMatchPrediction>[]);
      
      when(() => mockPredictionService.getSeasonWinnerPrediction())
          .thenAnswer((_) async => null);
      
      when(() => mockPredictionService.getPredictionStats())
          .thenAnswer((_) async => null);
      
      when(() => mockPredictionService.getPremierLeagueTeams())
          .thenAnswer((_) async {
        await Future.delayed(const Duration(milliseconds: 50));
        return <PremierLeagueTeam>[];
      });

      // Act
      final loadFuture = controller.loadAllPredictionData(forceRefresh: true);

      // Assert - Check states immediately after calling (during the future)
      
      // Let the microtasks process before checking
      await Future.delayed(Duration.zero);
      
      expect(controller.isMatchesLoading, true, reason: 'matches flag should be true during load');
      expect(controller.isWeeklyLoading, true, reason: 'weekly flag should be true during load');
      expect(controller.isSeasonLoading, true, reason: 'season flag should be true during load');
      expect(controller.isStatsLoading, true, reason: 'stats flag should be true during load');
      expect(controller.isTeamsLoading, true, reason: 'teams flag should be true during load');
      expect(controller.isLoading.value, true, reason: 'master loading flag should be true when any granular flag is true');

      // Wait for the load to complete
      await loadFuture;

      // Assert - Check states after completion
      expect(controller.isMatchesLoading, false, reason: 'matches flag should be false after load');
      expect(controller.isWeeklyLoading, false, reason: 'weekly flag should be false after load');
      expect(controller.isSeasonLoading, false, reason: 'season flag should be false after load');
      expect(controller.isStatsLoading, false, reason: 'stats flag should be false after load');
      expect(controller.isTeamsLoading, false, reason: 'teams flag should be false after load');
      expect(controller.isLoading.value, false, reason: 'master loading flag should be false when all granular flags are false');
    });

    test(
        'loadAllPredictionData ensures all flags are false even if an individual request throws an error',
        () async {
      // Arrange
      when(() => mockPredictionService.getUpcomingMatchesForPrediction(
            filterWithin24Hours: any(named: 'filterWithin24Hours'),
          )).thenThrow(Exception('Network timeout'));

      when(() => mockPredictionService.getLeagueWeeklyMatchPredictions())
          .thenThrow(Exception('Server error'));
      
      when(() => mockPredictionService.getSeasonWinnerPrediction())
          .thenThrow(Exception('Unauthorized'));
      
      when(() => mockPredictionService.getPredictionStats())
          .thenThrow(Exception('Format exception'));
      
      when(() => mockPredictionService.getPremierLeagueTeams())
          .thenThrow(Exception('Not found'));

      // Act
      await controller.loadAllPredictionData(forceRefresh: true);

      // Assert
      expect(controller.isMatchesLoading, false, reason: 'Flag should be reset despite error');
      expect(controller.isWeeklyLoading, false, reason: 'Flag should be reset despite error');
      expect(controller.isSeasonLoading, false, reason: 'Flag should be reset despite error');
      expect(controller.isStatsLoading, false, reason: 'Flag should be reset despite error');
      expect(controller.isTeamsLoading, false, reason: 'Flag should be reset despite error');
      expect(controller.isLoading.value, false, reason: 'Master flag should be reset despite error');
    });
    
    test(
        'Individual fetch method only triggers its specific flag and updates master flag',
        () async {
      // Arrange
      when(() => mockPredictionService.getPremierLeagueTeams())
          .thenAnswer((_) async {
        await Future.delayed(const Duration(milliseconds: 50));
        return <PremierLeagueTeam>[];
      });

      // Act
      final loadFuture = controller.getPremierLeagueTeams();

      // Assert immediately, because the loading flag is set synchronously
      // before the method awaits the mock API call.
      expect(controller.isTeamsLoading, true, reason: 'teams flag should be active');
      expect(controller.isLoading.value, true, reason: 'master flag should be active derived from teams flag');
      
      // Other flags should remain false
      expect(controller.isMatchesLoading, false);
      expect(controller.isWeeklyLoading, false);
      expect(controller.isSeasonLoading, false);

      await loadFuture;

      // Assert cleanup
      expect(controller.isTeamsLoading, false);
      expect(controller.isLoading.value, false);
    });
  });

  group('PredictionController: Per-Match Logic & Filtering', () {
    test('test_window_open_status_flips_true_when_matches_available', () {
      // REQUIREMENT: isPredictionWindowOpen MUST be true if any match is open
      
      // Initialize with empty
      controller.filteredMatchesForPrediction.clear();
      expect(controller.isPredictionWindowOpen(), false);

      // Add a match manually to simulate filtered results
      controller.filteredMatchesForPrediction.add({
        'matchId': 'match_1',
        'canPredict': true,
      });

      expect(controller.isPredictionWindowOpen(), true);
    });

    test('test_granular_filtering_rules_respect_server_authority', () {
      // REQUIREMENT: Controller must trust the server-side 'canPredict' flag
      
      final now = DateTime.now();
      final futureKickoff = now.add(const Duration(hours: 48)).toIso8601String();
      
      final mockMatches = [
        {
          'fixtureId': '1',
          'kickoff': futureKickoff,
          'canPredict': true, // Even if 48h away, if canPredict is true, it stays
          'isHidden': false,
        },
        {
          'fixtureId': '2',
          'kickoff': futureKickoff,
          'canPredict': false, // Server says closed
          'isHidden': false,
        },
        {
          'fixtureId': '3',
          'kickoff': futureKickoff,
          'canPredict': true,
          'isHidden': true, // Admin hid it
        }
      ];

      controller.upcomingMatches.assignAll(mockMatches);
      
      // Trigger local filtering (publicized in previous turn)
      controller.updateFilteredMatches();

      expect(controller.filteredMatchesForPrediction.length, 1);
      expect(controller.filteredMatchesForPrediction.first['fixtureId'], '1');
    });

    test('test_gameweek_isolation_prevents_multi_week_confusion', () {
      // REQUIREMENT: Only show matches from the same gameweek as the first open match
      
      final now = DateTime.now();
      final kickoff = now.add(const Duration(hours: 2)).toIso8601String();
      
      final mockMatches = [
        {
          'fixtureId': 'GW35_1',
          'week': 35,
          'kickoff': kickoff,
          'canPredict': true,
          'isHidden': false,
        },
        {
          'fixtureId': 'GW35_2',
          'week': 35,
          'kickoff': kickoff,
          'canPredict': true,
          'isHidden': false,
        },
        {
          'fixtureId': 'GW36_1',
          'week': 36, // Separate gameweek
          'kickoff': kickoff,
          'canPredict': true,
          'isHidden': false,
        }
      ];

      controller.upcomingMatches.assignAll(mockMatches);
      controller.updateFilteredMatches();

      expect(controller.filteredMatchesForPrediction.length, 2);
      expect(controller.filteredMatchesForPrediction.every((m) => m['week'] == 35), true);
    });
  });
}
