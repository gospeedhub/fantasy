import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../controllers/team_controller.dart';
import '../controllers/app_state_controller.dart';
import '../controllers/points_controller.dart';
import '../controllers/referral_controller.dart';
import '../controllers/league_controller.dart';
import '../controllers/scoring_controller.dart';
import '../controllers/prediction_controller.dart';
import '../services/referral_service.dart';
import '../services/profile_picture_service.dart';
import '../services/smart_invite_service.dart';
import '../services/premier_league_service.dart';
import '../services/league_service.dart';
import '../services/app_launch_service.dart';

/// Service responsible for clearing all user-specific state when logging out or deleting account
class StateClearService {
  static final GetStorage _storage = GetStorage();

  /// Clear all user-specific state from controllers and services
  static Future<void> clearAllUserState() async {
    try {
      print('🧹 StateClearService: Starting to clear all user state...');
      
      // Clear all controllers
      await _clearControllers();
      
      // Clear all services
      await _clearServices();
      
      // Clear local storage
      await _clearLocalStorage();
      
      print('✅ StateClearService: All user state cleared successfully');
    } catch (e) {
      print('❌ StateClearService: Error clearing user state: $e');
    }
  }

  /// Clear all controller state
  static Future<void> _clearControllers() async {
    try {
      print('🧹 StateClearService: Clearing controllers...');
      
      // Clear TeamController
      if (Get.isRegistered<TeamController>()) {
        final teamController = Get.find<TeamController>();
        teamController.clearAllData();
        print('✅ TeamController cleared');
      }
      
      // Clear AppStateController
      if (Get.isRegistered<AppStateController>()) {
        final appStateController = Get.find<AppStateController>();
        appStateController.clearAllData();
        print('✅ AppStateController cleared');
      }
      
      // Clear PointsController
      if (Get.isRegistered<PointsController>()) {
        final pointsController = Get.find<PointsController>();
        pointsController.clearAllData();
        print('✅ PointsController cleared');
      }
      
      // Clear ReferralController
      if (Get.isRegistered<ReferralController>()) {
        final referralController = Get.find<ReferralController>();
        referralController.clearAllData();
        print('✅ ReferralController cleared');
      }
      
      // Clear LeagueController
      if (Get.isRegistered<LeagueController>()) {
        final leagueController = Get.find<LeagueController>();
        leagueController.clearAllData();
        print('✅ LeagueController cleared');
      }
      
      // Clear ScoringController
      if (Get.isRegistered<ScoringController>()) {
        final scoringController = Get.find<ScoringController>();
        scoringController.clearAllData();
        print('✅ ScoringController cleared');
      }
      
      // Clear PredictionController
      if (Get.isRegistered<PredictionController>()) {
        final predictionController = Get.find<PredictionController>();
        predictionController.clearAllData();
        print('✅ PredictionController cleared');
      }
      
    } catch (e) {
      print('❌ StateClearService: Error clearing controllers: $e');
    }
  }

  /// Clear all service state
  static Future<void> _clearServices() async {
    try {
      print('🧹 StateClearService: Clearing services...');
      
      // Clear ReferralService
      if (Get.isRegistered<ReferralService>()) {
        final referralService = Get.find<ReferralService>();
        referralService.clearAllData();
        print('✅ ReferralService cleared');
      }
      
      // Clear ProfilePictureService
      if (Get.isRegistered<ProfilePictureService>()) {
        final profilePictureService = Get.find<ProfilePictureService>();
        profilePictureService.clearAllData();
        print('✅ ProfilePictureService cleared');
      }
      
      // Clear SmartInviteService
      if (Get.isRegistered<SmartInviteService>()) {
        final smartInviteService = Get.find<SmartInviteService>();
        smartInviteService.clearAllData();
        print('✅ SmartInviteService cleared');
      }
      
      // Clear PremierLeagueService
      if (Get.isRegistered<PremierLeagueService>()) {
        final premierLeagueService = Get.find<PremierLeagueService>();
        premierLeagueService.clearAllData();
        print('✅ PremierLeagueService cleared');
      }
      
      // Clear LeagueService
      if (Get.isRegistered<LeagueService>()) {
        final leagueService = Get.find<LeagueService>();
        leagueService.clearAllData();
        print('✅ LeagueService cleared');
      }
      
    } catch (e) {
      print('❌ StateClearService: Error clearing services: $e');
    }
  }

  /// Clear all local storage
  static Future<void> _clearLocalStorage() async {
    try {
      print('🧹 StateClearService: Clearing local storage...');
      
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
        
        // AppStateController keys
        'app_state_v1',
        'user_preferences_v1',
        
        // ReferralController keys
        'referral_stats_v1',
        'referral_hierarchy_v1',
        'referral_transactions_v1',
        
        // LeagueController keys
        'user_leagues_v1',
        'current_league_v1',
        'current_team_v1',
        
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
        'league_cache_v1',
        
        // Any other user-specific keys
        'user_data_v1',
        'user_settings_v1',
        'user_preferences_v1',
        'cached_user_data_v1',
      ];
      
      for (final key in keysToRemove) {
        if (_storage.hasData(key)) {
          _storage.remove(key);
          print('🗑️ Removed storage key: $key');
        }
      }
      
      // Clear any keys that contain user-specific data patterns
      final allKeys = _storage.getKeys();
      for (final key in allKeys) {
        if (_isUserSpecificKey(key)) {
          _storage.remove(key);
          print('🗑️ Removed user-specific key: $key');
        }
      }
      
      print('✅ Local storage cleared');
      
    } catch (e) {
      print('❌ StateClearService: Error clearing local storage: $e');
    }
  }

  /// Check if a storage key is user-specific
  static bool _isUserSpecificKey(String key) {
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
    
    return userSpecificPatterns.any((pattern) => key.toLowerCase().contains(pattern));
  }

  /// Reset app to initial state (useful for testing)
  static Future<void> resetAppToInitialState() async {
    try {
      print('🔄 StateClearService: Resetting app to initial state...');
      
      await clearAllUserState();
      
      // Reset app launch service
      if (Get.isRegistered<AppLaunchService>()) {
        final appLaunchService = Get.find<AppLaunchService>();
        appLaunchService.resetToFirstLaunch();
        print('✅ App reset to initial state');
      }
      
    } catch (e) {
      print('❌ StateClearService: Error resetting app: $e');
    }
  }
}
