import 'package:get/get.dart';
import '../services/auth_service.dart';
import '../services/smart_invite_service.dart';
import '../controllers/referral_controller.dart';
import '../controllers/team_controller.dart';
import '../controllers/team_management_controller.dart';
import '../controllers/fixtures_controller.dart';
import '../controllers/points_controller.dart';
import '../controllers/drafting_points_controller.dart';
import '../controllers/weekly_performance_controller.dart';

/// Service responsible for managing home screen data access
/// Separates data access logic from UI and business logic
class HomeService extends GetxService {
  final AuthService _authService = Get.find<AuthService>();
  final SmartInviteService _smartInviteService = Get.find<SmartInviteService>();

  @override
  void onInit() {
    super.onInit();
    print('HomeService initialized');
  }

  /// Load initial data for home screen immediately with parallel processing
  Future<void> loadInitialHomeData() async {
    try {
      print(
        '[INFO] HomeService: Loading initial data immediately with parallel processing...',
      );

      // Load critical data first (team state for UI)
      await _loadTeamDataImmediately();

      // Load remaining data in parallel for fastest response
      await Future.wait([
        _loadReferralDataImmediately(),
        _loadWeeklyDataImmediately(),
        _loadPointsDataImmediately(),
        _loadFixturesDataImmediately(),
      ]);

      print(
        '[SUCCESS] HomeService: Initial data loaded immediately with parallel processing',
      );
    } catch (e) {
      print('[ERROR] HomeService: Failed to load initial data: $e');
      rethrow;
    }
  }

  /// Load initial data with optimized parallel processing
  Future<void> loadInitialHomeDataOptimized() async {
    try {
      print(
        '[INFO] HomeService: Loading initial data with optimized parallel processing...',
      );

      // Create parallel tasks with different priorities
      final criticalTasks = [_loadTeamDataImmediately()];

      final backgroundTasks = [
        _loadReferralDataImmediately(),
        _loadWeeklyDataImmediately(),
        _loadPointsDataImmediately(),
        _loadFixturesDataImmediately(),
      ];

      // Load critical data first
      await Future.wait(criticalTasks);

      // Then load background data in parallel
      await Future.wait(backgroundTasks);

      print(
        '[SUCCESS] HomeService: Initial data loaded with optimized parallel processing',
      );
    } catch (e) {
      print(
        '[ERROR] HomeService: Failed to load initial data with optimization: $e',
      );
      rethrow;
    }
  }

  /// Load referral data immediately
  Future<void> _loadReferralDataImmediately() async {
    try {
      await _safeFind<ReferralController>()?.loadReferralStats();
      await _safeFind<DraftingPointsController>()?.loadDraftingPointsStatus();
    } catch (e) {
      print('[ERROR] HomeService: Failed to load referral data: $e');
    }
  }

  /// Load weekly performance data immediately
  Future<void> _loadWeeklyDataImmediately() async {
    try {
      final weeklyController = _safeFind<WeeklyPerformanceController>();
      if (weeklyController != null) {
        await Future.wait([
          weeklyController.loadAvailableGameweeks(),
          weeklyController.loadCurrentGameweek(),
        ]);
      }
    } catch (e) {
      print('[ERROR] HomeService: Failed to load weekly data: $e');
    }
  }

  /// Load team data immediately with optimized parallel processing
  Future<void> _loadTeamDataImmediately() async {
    try {
      final teamController = _safeFind<TeamController>();
      if (teamController != null) {
        // Use synchronous initialization for immediate UI display
        await teamController.initializeTeamStateSynchronously();

        // Force refresh in parallel with other operations
        Future.microtask(() => teamController.forceRefresh());
      }
    } catch (e) {
      print('[ERROR] HomeService: Failed to load team data: $e');
    }
  }

  /// Load points data immediately
  Future<void> _loadPointsDataImmediately() async {
    try {
      _safeFind<PointsController>()?.onInit();
    } catch (e) {
      print('[ERROR] HomeService: Failed to load points data: $e');
    }
  }

  /// Load fixtures data immediately
  Future<void> _loadFixturesDataImmediately() async {
    try {
      await _safeFind<FixturesController>()?.loadUpcomingFixtures();
    } catch (e) {
      print('[ERROR] HomeService: Failed to load fixtures data: $e');
    }
  }

  /// Refresh all data sources for home screen
  Future<void> refreshAllData() async {
    try {
      // Refresh user authentication
      await _authService.refreshCurrentUser();

      // Refresh referral data
      final referralController = _safeFind<ReferralController>();
      await referralController?.refreshAllData();

      // Refresh team state
      final teamController = _safeFind<TeamController>();
      await teamController?.forceRefresh();
    } catch (e) {
      print('Error refreshing all data: $e');
      rethrow;
    }
  }

  /// Share points/invite link using smart invite service
  Future<void> sharePointsInvite() async {
    try {
      final currentUser = _authService.currentUser;
      final referralController = _safeFind<ReferralController>();

      if (currentUser != null &&
          referralController?.stats.value?.inviteCode != null) {
        await _smartInviteService.shareSmartInviteLink(
          referrerId: currentUser.uid,
          inviteCode: referralController!.stats.value!.inviteCode!,
          customMessage: 'Join me on Fantasy League!',
        );
      } else {
        throw Exception('User or invite code not available');
      }
    } catch (e) {
      print('Error sharing invite link: $e');
      rethrow;
    }
  }

  /// Get team status information using TeamManagementController (same as team management screen)
  Map<String, dynamic> getTeamStatus() {
    final teamManagementController = _safeFind<TeamManagementController>();
    if (teamManagementController == null) {
      print(
        '[WARNING] TeamManagementController not available, falling back to TeamController',
      );
      final teamController = _safeFind<TeamController>();
      if (teamController == null) {
        return {
          'hasTeam': false,
          'hasDraft': false,
          'isViewMode': false,
          'draftInfo': null,
        };
      }
      return {
        'hasTeam': teamController.hasTeam.value,
        'hasDraft': teamController.hasDraftTeam.value,
        'isViewMode': teamController.isViewMode.value,
        'draftInfo': teamController.draftTeamInfo.value,
      };
    }

    // Use TeamManagementController (same logic as team management screen)
    return {
      'hasTeam': teamManagementController.hasTeam.value,
      'hasDraft': teamManagementController.hasDraftTeam.value,
      'isViewMode': !teamManagementController
          .showProcessingState
          .value, // Not in processing = view mode
      'draftInfo': null, // TeamManagementController doesn't use draftInfo
    };
  }

  /// Check if team is complete (should hide team card)
  bool isTeamComplete() {
    final teamStatus = getTeamStatus();
    return teamStatus['hasTeam'] == true && teamStatus['isViewMode'] == true;
  }

  /// Get team card configuration based on current state
  /// Matches the behavior from the provided home_screen.dart code
  Map<String, dynamic> getTeamCardConfig() {
    final teamStatus = getTeamStatus();
    final hasTeam = teamStatus['hasTeam'] as bool;
    final hasDraft = teamStatus['hasDraft'] as bool;
    final isViewMode = teamStatus['isViewMode'] as bool;
    final draftInfo = teamStatus['draftInfo'] as Map<String, dynamic>?;

    // Debug logging for state analysis (matching provided code)
    print(
      '[DEBUG] Team Card State: hasTeam=$hasTeam, hasDraft=$hasDraft, isViewMode=$isViewMode, draftInfo=${draftInfo != null}',
    );

    // Check if team is complete (has saved team and is in view mode)
    final isTeamComplete = hasTeam && isViewMode;

    // Hide entire card if team is complete
    // Complete teams should access management via bottom navigation "My Team" tab
    if (isTeamComplete) {
      print('[DEBUG] Card hidden: Team is complete');
      return {'showCard': false};
    }

    // User has a team but not in view mode (editing mode) - hide card
    // Team management should be accessed via bottom navigation "My Team" tab
    if (hasTeam && !isViewMode) {
      print(
        '[DEBUG] Card hidden: Team exists but not in view mode - access via bottom nav',
      );
      return {'showCard': false};
    }

    // User has an incomplete draft
    if (hasDraft && draftInfo != null) {
      final playerCount =
          draftInfo['playerCount'] ?? 0; // Only starting XI count
      print(
        '[DEBUG] Card state: Draft mode with $playerCount starting XI players',
      );

      if (playerCount > 0) {
        // User has some players selected in starting XI
        return {
          'showCard': true,
          'color': 'orange',
          'title': 'Continue Draft',
          'subtitle': 'Complete your team draft ($playerCount/11 players)',
          'icon': 'edit',
          'buttonText': 'Continue',
          'action': 'continue_draft',
          'draftInfo': draftInfo,
        };
      } else {
        // User has a draft but no players selected in starting XI - treat as new draft
        return {
          'showCard': true,
          'color': 'purple',
          'title': 'Start Drafting',
          'subtitle': 'Choose an EPL team and draft your players',
          'icon': 'edit',
          'buttonText': 'Start',
          'action': 'start_draft',
        };
      }
    }

    // No team or draft
    print('[DEBUG] Card state: No team or draft - showing start option');
    return {
      'showCard': true,
      'color': 'purple',
      'title': 'Draft Team',
      'subtitle': 'Choose an EPL team and draft your players',
      'icon': 'edit',
      'buttonText': 'Start',
      'action': 'start_draft',
    };
  }

  /// Get welcome card data for carousel
  List<Map<String, dynamic>> getWelcomeCardsData() {
    return [
      {
        'index': 0,
        'bgImage': 'lib/assets/images/Onscreen/card1.png',
        'title': "Welcome to the Challenge!🏆",
        'subtitle':
            "Draft your Team, Earn points, climb the ranks & unlock exciting rewards.",
        'location': "Fantasy League",
        'dateRange': "Season 2025/26",
        'accentColor': 0xFFFFD700, // Gold
        'buttonText': 'See How',
        'route': 'coming_soon', // Special route for snackbar
      },
      {
        'index': 1,
        'bgImage': 'lib/assets/images/Onscreen/card2.png',
        'title': "Score Big, Rise Higher! ⚽🔥",
        'subtitle': "Predict matches, invite friends & collect points.",
        'location': "20 Teams Competing",
        'dateRange': "Weekly Fixtures",
        'accentColor': 0xFF00FF88, // Bright green
        'buttonText': 'Prediction',
        'route': '/predictions',
      },
      {
        'index': 2,
        'bgImage': 'lib/assets/images/Onscreen/card3.png',
        'title': "Real Prizes Await 🎁",
        'subtitle': "Compete for weekly & seasonal grand prizes.",
        'location': "Global Leaderboard",
        'dateRange': "Every Game Week",
        'accentColor': 0xFFFF6B35, // Orange
        'buttonText': 'Reward',
        'route': '/awards',
      },
    ];
  }

  /// Get quick actions data
  List<Map<String, dynamic>> getQuickActionsData() {
    return [
      {
        'icon': 'analytics',
        'title': 'Player Stats',
        'subtitle': 'View player stats and scores',
        'color': 'indigo',
        'route': '/scoring/players',
      },
      {
        'icon': 'sports_soccer',
        'title': 'Predictions',
        'subtitle': 'weekly and season winner predictions',
        'color': 'teal',
        'route': '/predictions',
      },
      {
        'icon': 'sports_soccer',
        'title': 'prediction dashboard',
        'subtitle': 'view your predictions',
        'color': 'amber',
        'route': '/prediction-dashboard',
      },
      {
        'icon': 'live_tv',
        'title': 'Live Matches',
        'subtitle': 'Track live updates',
        'color': 'red',
        'route': '/live-matches',
      },
    ];
  }

  /// Get league shortcuts data
  List<Map<String, dynamic>> getLeagueShortcutsData() {
    return [
      {
        'icon': 'sports_soccer',
        'title': 'Teams',
        'subtitle': 'View all teams',
        'color': 'purple',
        'route': '/premier-league-teams',
      },
      {
        'icon': 'table_chart',
        'title': 'Leaderboards',
        'subtitle': 'View Leaderboards',
        'color': 'blue',
        'route': '/leaderboards',
      },
    ];
  }

  /// Get league cards data (alias for getLeagueShortcutsData)
  List<Map<String, dynamic>> getLeagueCardsData() {
    return getLeagueShortcutsData();
  }

  /// Safe controller finder helper
  T? _safeFind<T>() {
    try {
      return Get.find<T>();
    } catch (_) {
      return null;
    }
  }
}
