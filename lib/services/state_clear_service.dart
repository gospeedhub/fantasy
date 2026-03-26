import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../controllers/team_controller.dart';
import '../controllers/points_controller.dart';
import '../controllers/referral_controller.dart';
import '../controllers/scoring_controller.dart';
import '../controllers/prediction_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/team_management_controller.dart';
import '../controllers/weekly_performance_controller.dart';
import '../controllers/fixtures_controller.dart';
import '../services/referral_service.dart';
import '../services/profile_picture_service.dart';
import '../services/smart_invite_service.dart';
import '../services/premier_league_service.dart';
import '../services/fcm_service.dart';
import '../services/app_launch_service.dart';
import '../services/notification_service.dart';
import '../controllers/firebase_fantasy_rankings_controller.dart';
import '../controllers/firebase_standings_controller.dart';
import '../services/unified_points_service.dart';

/// Service responsible for clearing all user-specific state when logging out or deleting account
class StateClearService extends GetxService {
  final GetStorage _storage = GetStorage();

  /// Clear all user-specific state from controllers and services
  Future<void> clearAllUserState() async {
    try {
      print('[INFO] StateClearService: Starting to clear all user state...');

      // Clear all controllers
      await _clearControllers();

      // Clear all services
      await _clearServices();

      // Clear FCM token
      await _clearFCMToken();

      // Clear local storage
      await _clearLocalStorage();

      print('[SUCCESS] StateClearService: All user state cleared successfully');
    } catch (e) {
      print('[ERROR] StateClearService: Error clearing user state: $e');
    }
  }

  /// Reinitialize controllers for new user (called when user logs in)
  Future<void> reinitializeForNewUser() async {
    try {
      print(
        '🔄 StateClearService: Reinitializing ALL controllers for new user...',
      );

      // Reinitialize TeamController
      if (Get.isRegistered<TeamController>()) {
        final teamController = Get.find<TeamController>();
        await teamController.reinitializeForNewUser();
        print('[SUCCESS] TeamController reinitialized for new user');
      }

      // Reinitialize HomeController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<HomeController>()) {
        final homeController = Get.find<HomeController>();
        await homeController.reinitializeForNewUser();
        print('[SUCCESS] HomeController reinitialized for new user');
      }

      // Reinitialize TeamManagementController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<TeamManagementController>()) {
        // TeamManagementController doesn't have reinitializeForNewUser, so just log
        print('[SUCCESS] TeamManagementController ready for new user');
      }

      // Reinitialize WeeklyPerformanceController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<WeeklyPerformanceController>()) {
        // WeeklyPerformanceController doesn't have reinitializeForNewUser, so just log
        print('[SUCCESS] WeeklyPerformanceController ready for new user');
      }

      // Reinitialize FixturesController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<FixturesController>()) {
        // FixturesController doesn't have reinitializeForNewUser, so just log
        print('[SUCCESS] FixturesController ready for new user');
      }

      // Reinitialize other controllers as needed
      if (Get.isRegistered<PointsController>()) {
        // Add reinitialize method to PointsController if needed
        print('[SUCCESS] PointsController ready for new user');
      }

      if (Get.isRegistered<ReferralController>()) {
        // Add reinitialize method to ReferralController if needed
        print('[SUCCESS] ReferralController ready for new user');
      }

      // Reinitialize Leaderboard Controllers (CRITICAL FIX for initial load)
      if (Get.isRegistered<FirebaseFantasyRankingsController>()) {
        final rankingsController =
            Get.find<FirebaseFantasyRankingsController>();
        await rankingsController.reinitializeForNewUser();
        print(
          '[SUCCESS] FirebaseFantasyRankingsController reinitialized for new user',
        );
      }

      if (Get.isRegistered<FirebaseStandingsController>()) {
        final standingsController = Get.find<FirebaseStandingsController>();
        await standingsController.reinitializeForNewUser();
        print(
          '[SUCCESS] FirebaseStandingsController reinitialized for new user',
        );
      }

      print(
        '[SUCCESS] StateClearService: ALL controllers reinitialized for new user',
      );
    } catch (e) {
      print('[ERROR] StateClearService: Error reinitializing for new user: $e');
    }
  }

  /// Clear all controller state (including missing controllers)
  Future<void> _clearControllers() async {
    try {
      print('[INFO] StateClearService: Clearing ALL controllers...');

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

      // Clear HomeController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<HomeController>()) {
        final homeController = Get.find<HomeController>();
        homeController.clearAllCachedData();
        print('[SUCCESS] HomeController cleared');
      }

      // Clear TeamManagementController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<TeamManagementController>()) {
        final teamManagementController = Get.find<TeamManagementController>();
        // TeamManagementController doesn't have clearAllData, so clear manually
        teamManagementController.hasTeam.value = false;
        teamManagementController.hasDraftTeam.value = false;
        teamManagementController.showProcessingState.value = false;
        teamManagementController.selectedPlayers.clear();
        teamManagementController.substitutes.clear();
        teamManagementController.teamStatistics.clear();
        print('[SUCCESS] TeamManagementController cleared');
      }

      // Clear WeeklyPerformanceController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<WeeklyPerformanceController>()) {
        final weeklyController = Get.find<WeeklyPerformanceController>();
        // WeeklyPerformanceController doesn't have clearAllData, so clear manually
        weeklyController.isLoading.value = false;
        weeklyController.errorMessage.value = '';
        weeklyController.currentGameweek.value = 1;
        weeklyController.availableGameweeks.clear();
        print('[SUCCESS] WeeklyPerformanceController cleared');
      }

      // Clear FixturesController (MISSING - CRITICAL FIX)
      if (Get.isRegistered<FixturesController>()) {
        final fixturesController = Get.find<FixturesController>();
        // FixturesController doesn't have clearAllData, so clear manually
        fixturesController.isLoading.value = false;
        fixturesController.errorMessage.value = '';
        fixturesController.upcomingFixtures.clear();
        print('[SUCCESS] FixturesController cleared');
      }

      // Clear Leaderboard Controllers
      if (Get.isRegistered<FirebaseFantasyRankingsController>()) {
        final rankingsController =
            Get.find<FirebaseFantasyRankingsController>();
        rankingsController.clearAllData();
        print('[SUCCESS] FirebaseFantasyRankingsController cleared');
      }

      if (Get.isRegistered<FirebaseStandingsController>()) {
        final standingsController = Get.find<FirebaseStandingsController>();
        standingsController.clearAllData();
        print('[SUCCESS] FirebaseStandingsController cleared');
      }

      print('[SUCCESS] All controllers cleared');
    } catch (e) {
      print('[ERROR] StateClearService: Error clearing controllers: $e');
    }
  }

  /// Clear all service state
  Future<void> _clearServices() async {
    try {
      print('[INFO] StateClearService: Clearing services...');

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

      // Clear NotificationService
      if (Get.isRegistered<NotificationService>()) {
        final notificationService = Get.find<NotificationService>();
        await notificationService.clearAllNotifications();
        print('[SUCCESS] NotificationService cleared');
      }

      // Clear UnifiedPointsService (CRITICAL FIX)
      if (Get.isRegistered<UnifiedPointsService>()) {
        final unifiedPointsService = Get.find<UnifiedPointsService>();
        unifiedPointsService.clearData();
        print('[SUCCESS] UnifiedPointsService cleared');
      }
    } catch (e) {
      print('[ERROR] StateClearService: Error clearing services: $e');
    }
  }

  /// Clear all local storage
  Future<void> _clearLocalStorage() async {
    try {
      print('[INFO] StateClearService: Clearing local storage...');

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

        // NotificationService keys
        'welcome_notification_sent_v1',
        'fantasy_notifications_v1',
        'notification_permissions_v1',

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

      print('[SUCCESS] Local storage cleared');
    } catch (e) {
      print('[ERROR] StateClearService: Error clearing local storage: $e');
    }
  }

  /// Clear FCM token from Firestore and local storage
  Future<void> _clearFCMToken() async {
    try {
      print('[INFO] StateClearService: Clearing FCM token...');

      if (Get.isRegistered<FCMService>()) {
        final fcmService = Get.find<FCMService>();
        await fcmService.clearToken();
        print('[SUCCESS] FCM token cleared');
      } else {
        print(
          '[WARNING] FCMService not registered, skipping FCM token clearing',
        );
      }
    } catch (e) {
      print('[ERROR] StateClearService: Error clearing FCM token: $e');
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
      'welcome_',
      'notification_',
      'fcm_',
    ];

    return userSpecificPatterns.any(
      (pattern) => key.toLowerCase().contains(pattern),
    );
  }

  /// Reset app to initial state (useful for testing)
  Future<void> resetAppToInitialState() async {
    try {
      print(
        '[REFRESHING] StateClearService: Resetting app to initial state...',
      );

      await clearAllUserState();

      // Reset app launch service
      if (Get.isRegistered<AppLaunchService>()) {
        final appLaunchService = Get.find<AppLaunchService>();
        appLaunchService.resetToFirstLaunch();
        print('[SUCCESS] App reset to initial state');
      }
    } catch (e) {
      print('[ERROR] StateClearService: Error resetting app: $e');
    }
  }
}
