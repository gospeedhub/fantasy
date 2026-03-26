import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../controllers/team_controller.dart';
import '../controllers/points_controller.dart';
import '../controllers/referral_controller.dart';
import '../controllers/scoring_controller.dart';
import '../controllers/prediction_controller.dart';
import '../services/referral_service.dart';
import '../services/profile_picture_service.dart';
import '../services/smart_invite_service.dart';
import '../services/premier_league_service.dart';
import '../services/auth_service.dart';

/// Progressive State Clear Service for optimized logout performance
/// Clears state in phases to provide immediate UI feedback
class ProgressiveStateClearService {
  static final GetStorage _storage = GetStorage();

  /// Clear state progressively for immediate UI feedback
  static Future<void> clearStateProgressively() async {
    try {
      print(
        '[INFO] ProgressiveStateClearService: Starting progressive state clearing...',
      );

      // Phase 1: Clear UI state (immediate)
      _clearUIState();

      // Phase 2: Clear controllers (fast)
      await _clearControllers();

      // Phase 3: Clear services (background)
      Future.microtask(() => _clearServices());

      // Phase 4: Clear storage (background)
      Future.microtask(() => _clearStorage());

      print(
        '[SUCCESS] ProgressiveStateClearService: Progressive clearing initiated',
      );
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error in progressive clearing: $e',
      );
    }
  }

  /// Phase 1: Clear UI-visible state immediately
  static void _clearUIState() {
    try {
      print('[INFO] ProgressiveStateClearService: Clearing UI state...');

      // Clear ReferralController UI state
      if (Get.isRegistered<ReferralController>()) {
        final referralController = Get.find<ReferralController>();
        referralController.stats.value = null;
        referralController.transactions.clear();
        referralController.hierarchy.clear();
        print('[SUCCESS] ReferralController UI state cleared');
      }

      // Clear PointsController UI state
      if (Get.isRegistered<PointsController>()) {
        final pointsController = Get.find<PointsController>();
        pointsController.totalPoints.value = 0;
        pointsController.availableBudget.value =
            1000; // Reset to default budget
        pointsController.transactions.clear();
        print('[SUCCESS] PointsController UI state cleared');
      }

      // Clear TeamController UI state
      if (Get.isRegistered<TeamController>()) {
        final teamController = Get.find<TeamController>();
        teamController.selected.clear();
        teamController.substitutes.clear();
        teamController.selectedFormation.value = null;
        teamController.selectedManagerName.value = '';
        teamController.teamName.value = 'My Team';
        teamController.currentSavedTeam.value = null;
        print('[SUCCESS] TeamController UI state cleared');
      }

      // Clear ScoringController UI state
      if (Get.isRegistered<ScoringController>()) {
        final scoringController = Get.find<ScoringController>();
        scoringController.scoringConfig.value = {};
        scoringController.playerStatistics.clear();
        scoringController.leaderboard.clear();
        print('[SUCCESS] ScoringController UI state cleared');
      }

      // Clear PredictionController UI state
      if (Get.isRegistered<PredictionController>()) {
        final predictionController = Get.find<PredictionController>();
        predictionController.seasonPredictions.clear();
        predictionController.weeklyPredictions.clear();
        predictionController.upcomingMatches.clear();
        predictionController.predictionStats.value = null;
        predictionController.predictionLeaderboard.clear();
        print('[SUCCESS] PredictionController UI state cleared');
      }

      print('[SUCCESS] UI state clearing completed');
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error clearing UI state: $e',
      );
    }
  }

  /// Phase 2: Clear controllers (fast operations)
  static Future<void> _clearControllers() async {
    try {
      print('[INFO] ProgressiveStateClearService: Clearing controllers...');

      // Clear TeamController
      if (Get.isRegistered<TeamController>()) {
        final teamController = Get.find<TeamController>();
        teamController.clearAllData();
        print('[SUCCESS] TeamController cleared');
      }

      // Clear PointsController
      if (Get.isRegistered<PointsController>()) {
        final pointsController = Get.find<PointsController>();
        pointsController.clearAllData();
        print('[SUCCESS] PointsController cleared');
      }

      // Clear ReferralController
      if (Get.isRegistered<ReferralController>()) {
        final referralController = Get.find<ReferralController>();
        referralController.clearAllData();
        print('[SUCCESS] ReferralController cleared');
      }

      // Clear ScoringController
      if (Get.isRegistered<ScoringController>()) {
        final scoringController = Get.find<ScoringController>();
        scoringController.clearAllData();
        print('[SUCCESS] ScoringController cleared');
      }

      // Clear PredictionController
      if (Get.isRegistered<PredictionController>()) {
        final predictionController = Get.find<PredictionController>();
        predictionController.clearAllData();
        print('[SUCCESS] PredictionController cleared');
      }

      print('[SUCCESS] Controllers clearing completed');
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error clearing controllers: $e',
      );
    }
  }

  /// Phase 3: Clear services (background operations)
  static Future<void> _clearServices() async {
    try {
      print('🔧 ProgressiveStateClearService: Clearing services...');

      // Clear ReferralService
      if (Get.isRegistered<ReferralService>()) {
        final referralService = Get.find<ReferralService>();
        referralService.clearAllData();
        print('[SUCCESS] ReferralService cleared');
      }

      // Clear ProfilePictureService
      if (Get.isRegistered<ProfilePictureService>()) {
        final profilePictureService = Get.find<ProfilePictureService>();
        profilePictureService.clearAllData();
        print('[SUCCESS] ProfilePictureService cleared');
      }

      // Clear SmartInviteService
      if (Get.isRegistered<SmartInviteService>()) {
        final smartInviteService = Get.find<SmartInviteService>();
        smartInviteService.clearAllData();
        print('[SUCCESS] SmartInviteService cleared');
      }

      // Clear PremierLeagueService
      if (Get.isRegistered<PremierLeagueService>()) {
        final premierLeagueService = Get.find<PremierLeagueService>();
        premierLeagueService.clearAllData();
        print('[SUCCESS] PremierLeagueService cleared');
      }

      print('[SUCCESS] Services clearing completed');
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error clearing services: $e',
      );
    }
  }

  /// Phase 4: Clear storage (background operations)
  static Future<void> _clearStorage() async {
    try {
      print('💾 ProgressiveStateClearService: Clearing storage...');

      // Clear all user-specific storage keys
      final keysToRemove = [
        // TeamController keys
        'fantasy_team_selected_players_v3',
        'fantasy_team_formation_v2',
        'fantasy_team_coach_v1',
        'fantasy_team_name_v1',

        // PointsController keys
        'fantasy_points_total_v2',
        'fantasy_budget_v2',
        'fantasy_transactions_v2',

        // ReferralController keys
        'referral_stats_v1',
        'referral_hierarchy_v1',
        'referral_transactions_v1',

        // ScoringController keys
        'scoring_config_v1',
        'scoring_history_v1',

        // PredictionController keys
        'user_predictions_v1',
        'prediction_history_v1',

        // Service keys
        'profile_picture_url_v1',
        'smart_invite_data_v1',
        'premier_league_cache_v1',

        // Any other user-specific keys
        'user_data_v1',
        'user_settings_v1',
        'user_preferences_v1',
        'cached_user_data_v1',
      ];

      for (final key in keysToRemove) {
        // Double check we don't accidentally remove pre-auth invitation data
        if (key == 'pending_invite_code' || key == 'pending_inviter_data') {
          continue;
        }

        if (_storage.hasData(key)) {
          _storage.remove(key);
          print('[INFO] Removed storage key: $key');
        }
      }

      // Clear any keys that contain user-specific data patterns
      final allKeys = _storage.getKeys();
      for (final key in allKeys) {
        if (_isUserSpecificKey(key)) {
          _storage.remove(key);
          print('[INFO] Removed user-specific key: $key');
        }
      }

      print('[SUCCESS] Storage clearing completed');
    } catch (e) {
      print('[ERROR] ProgressiveStateClearService: Error clearing storage: $e');
    }
  }

  /// Check if a storage key is user-specific
  static bool _isUserSpecificKey(String key) {
    // Specifically protect pre-authentication invitation data
    if (key == 'pending_invite_code' || key == 'pending_inviter_data') {
      return false;
    }

    final userSpecificPatterns = [
      'user_',
      'fantasy_',
      'referral_',
      'league_',
      'team_',
      'points_',
      'prediction_',
      'scoring_',
      'profile_',
      'invite_',
      'cached_',
    ];

    return userSpecificPatterns.any(
      (pattern) => key.toLowerCase().contains(pattern),
    );
  }

  /// Clear all state immediately (fallback method)
  static Future<void> clearAllStateImmediately() async {
    try {
      print(
        '⚡ ProgressiveStateClearService: Clearing all state immediately...',
      );

      // Clear UI state first
      _clearUIState();

      // Clear everything else
      await _clearControllers();
      await _clearServices();
      await _clearStorage();

      // Clear logout flag
      _clearLogoutFlag();

      print('[SUCCESS] All state cleared immediately');
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error in immediate clearing: $e',
      );
    }
  }

  /// Clear logout flag from AuthService
  static void _clearLogoutFlag() {
    try {
      if (Get.isRegistered<AuthService>()) {
        final authService = Get.find<AuthService>();
        authService.isLoggingOut.value = false;
        print('[SUCCESS] Logout flag cleared');
      }
    } catch (e) {
      print(
        '[ERROR] ProgressiveStateClearService: Error clearing logout flag: $e',
      );
    }
  }
}
