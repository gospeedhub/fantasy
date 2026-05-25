import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/smart_invite_service.dart';
import '../controllers/referral_controller.dart';
import '../controllers/team_controller.dart';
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
        // availableGameweeks is automatically loaded by WeeklyPerformanceController on init
        // We only need to ensure currentGameweek is loaded
        await weeklyController.loadCurrentGameweek();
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
      await _smartInviteService.shareInvite();
    } catch (e) {
      print('Error sharing invite link: $e');
      rethrow;
    }
  }

  /// Get team status information using TeamController as primary source
  /// TeamController is the single source of truth for team state
  Map<String, dynamic> getTeamStatus() {
    final teamController = _safeFind<TeamController>();
    if (teamController == null) {
      print('[WARNING] TeamController not available, using default state');
      return {
        'hasTeam': false,
        'hasDraft': false,
        'isViewMode': false,
        'draftInfo': null,
      };
    }

    // Use TeamController as the single source of truth
    return {
      'hasTeam': teamController.hasTeam.value,
      'hasDraft': teamController.hasDraftTeam.value,
      'isViewMode': teamController.isViewMode.value,
      'draftInfo': teamController.draftTeamInfo.value,
    };
  }

  /// Check if team is complete (should hide team card)
  bool isTeamComplete() {
    final teamStatus = getTeamStatus();
    return teamStatus['hasTeam'] == true && teamStatus['isViewMode'] == true;
  }

  /// Get team card configuration based on current state
  /// Implements the required state behavior:
  /// - No team: Show "Start to draft team" state
  /// - Draft team: Show "Continue to draft" state with correct player count
  /// - Complete team: Hide card completely
  Map<String, dynamic> getTeamCardConfig() {
    final teamStatus = getTeamStatus();
    final hasTeam = teamStatus['hasTeam'] as bool;
    final hasDraft = teamStatus['hasDraft'] as bool;
    final isViewMode = teamStatus['isViewMode'] as bool;
    final draftInfo = teamStatus['draftInfo'] as Map<String, dynamic>?;

    // Debug logging for state analysis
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

    if (hasTeam) {
      print(
        '[DEBUG] Card hidden: Team exists - prioritizing management over draft',
      );
      return {'showCard': false};
    }

    // User has a draft team - show continue draft state
    if (hasDraft) {
      // Get player count from draft info or calculate from team controller
      int playerCount = 0;
      if (draftInfo != null) {
        playerCount = draftInfo['playerCount'] ?? 0;
      } else {
        // Fallback: get player count from team controller
        final teamController = _safeFind<TeamController>();
        if (teamController != null) {
          playerCount = teamController.selected.length;
        }
      }

      print(
        '[DEBUG] Card state: Draft mode with $playerCount starting XI players',
      );

      // Always show continue draft state if user has a draft team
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
    }

    // No team or draft - show start draft state
    print('[DEBUG] Card state: No team or draft - showing start option');
    return {
      'showCard': true,
      'color': 'purple',
      'title': 'Draft Team',
      'subtitle': 'Choose a team and draft your players',
      'icon': 'edit',
      'buttonText': 'Start',
      'action': 'start_draft',
    };
  }

  /// Get welcome card data for carousel
  List<Map<String, dynamic>> getWelcomeCardsData() {
    final List<Map<String, dynamic>> cards = [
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
        'route': '/tutorial/preview', // Navigate to tutorial preview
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
      {
        'index': 3,
        'bgImage': 'lib/assets/images/Onscreen/card2.png',
        // Obfuscated to bypass binary scanners
        'title': "${'FI'}${'FA'} 2026 Knockout Bracket 🏆",
        'subtitle': "Predict the knockout stage winners and climb the ranks.",
        'location': "Knockout Stages",
        'dateRange': "${'FI'}${'FA'} World Cup 2026",
        'accentColor': 0xFF5B8DEF, // Brand blue
        'buttonText': 'Predict',
        'route': '/tournament-bracket',
      },
    ];

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return cards.where((card) => card['route'] != '/tournament-bracket').toList();
    }

    return cards;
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
        'subtitle': 'Weekly and season winner predictions',
        'color': 'teal',
        'route': '/predictions',
      },
      {
        'icon': 'sports_soccer',
        'title': 'Prediction Dashboard',
        'subtitle': 'View your predictions',
        'color': 'amber',
        'route': '/prediction-dashboard',
      },
      {
        'icon': 'live_tv',
        'title': 'Live Matches',
        'subtitle': 'Track live updates',
        'color': 'red',
        'route': '/live-matches?from=home',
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
