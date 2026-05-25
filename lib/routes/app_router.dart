import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'tutorial_onboarding_guard.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/auth/onboarding_tutorial_screen.dart';
import '../screens/auth/tutorial_preview_screen.dart';
import '../screens/auth/account_restriction_screen.dart';
import '../screens/auth/auth_bridge_screen.dart';
import '../services/auth_service.dart';
// import '../screens/home/home_screen.dart'; // Mapped to MainScreen

import '../screens/fantasy_team/team_builder_screen.dart';
import '../screens/fantasy_team/team_preview_screen.dart';
import '../screens/premier_league/premier_league_teams_screen.dart';
import '../screens/premier_league/team_details_screen.dart';
import '../screens/premier_league/player_details_screen.dart';
import '../screens/premier_league/league_table_screen.dart';
import '../screens/leaderboards/leaderboards_screen.dart';
import '../screens/leaderboards/all_weeks_rankings_screen.dart';
// import '../screens/profile/profile_screen.dart'; // Mapped to MainScreen
import '../widgets/auth_wrapper.dart';

import '../screens/referral/invite_screen.dart';
import '../screens/referral/network_screen.dart';
// import '../screens/referral/referral_stats_screen.dart'; // Mapped to MainScreen
import '../screens/scoring/players_list_screen.dart';

import '../screens/predictions/prediction_dashboard_screen.dart';
import '../screens/predictions/predictions_screen.dart';
import '../screens/predictions/live_match_updates_screen.dart';
import '../screens/predictions/season_winner_prediction_screen.dart';
import '../screens/predictions/weekly_match_prediction_screen.dart';
import '../screens/predictions/fifa_bracket_screen.dart';

import '../screens/fantasy_team/team_statistics_screen.dart';
// import '../screens/league/epl_team_selection_screen.dart';
import '../screens/fantasy_team/team_creation_screen.dart';
// import '../screens/fantasy_team/team_management_screen.dart'; // Mapped to MainScreen
import '../screens/team_performance/team_performance_screen.dart';
import '../screens/awards/awards_screen.dart';

import '../screens/main/main_screen.dart';
import '../screens/points/points_analysis_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/legal/privacy_policy_screen.dart';
import '../screens/legal/terms_of_service_screen.dart';
import '../screens/legal/data_deletion_screen.dart';

import '../screens/support/help_faq_screen.dart';
import '../screens/support/contact_support_screen.dart';
import '../screens/support/about_app_screen.dart';
import '../screens/landing/landing_page_screen.dart';

class AppRoutes {
  static const splash = kIsWeb ? '/splash' : '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const home = '/home';
  static const leagueJoin = '/league/join';
  static const leagueTeamDraft = '/league/draft';
  static const fantasyTeamBuilder = '/fantasy-team-builder';
  static const teamBuilder = '/team-builder';
  static const teamPreview = '/team-preview';
  static const premierLeagueTeams = '/premier-league-teams';
  static const teamDetails = '/team-details';
  static const playerDetails = '/player-details';
  static const profile = '/profile';
  static const auth = kIsWeb ? '/' : '/auth';
  static const referralInvite = '/referral/invite';
  static const referralStats = '/referral/stats';
  static const referralNetwork = '/referral/network';
  static const playersList = '/scoring/players';
  static const predictions = '/predictions';
  static const predictionDashboard = '/prediction-dashboard';
  static const liveMatches = '/live-matches';
  static const seasonWinnerPrediction = '/predictions/season-winner';
  static const weeklyMatchPrediction = '/predictions/weekly-match';
  static const leagueDetails = '/league/details';
  static const teamStatistics = '/team-statistics';
  static const eplTeamSelection = '/league/team-selection';
  static const teamManagement = '/team-management';
  static const leagueTable = '/league-table';
  static const leaderboards = '/leaderboards';
  static const allWeeksRankings = '/all-weeks-rankings';
  static const fifaBracket = '/tournament-bracket';

  static const teamPerformance = '/team-performance';
  static const pointsAnalysis = '/points-analysis';
  static const awards = '/awards';
  static const tutorialOnboarding = '/tutorial/onboarding';
  static const tutorialPreview = '/tutorial/preview';
  static const settings = '/settings';

  static const main = '/main';

  // Legal
  static const privacyPolicy = '/legal/privacy';
  static const termsOfService = '/legal/terms';
  static const dataDeletion = '/legal/data-deletion';

  // Support
  static const helpFAQ = '/support/faq';
  static const contactSupport = '/support/contact';
  static const aboutApp = '/support/about';
  static const teamCreation = '/team/create';
  static const landing = '/landing';
  static const accountRestriction = '/accountrestriction';
  static const portalSwitch = '/portal-switch';

  static final routes = [
    GetPage(name: splash, page: () => const SplashScreen()),
    GetPage(name: onboarding, page: () => const OnboardingScreen()),
    GetPage(name: auth, page: () => const AuthWrapper()),
    GetPage(name: login, page: () => const LoginScreen()),
    GetPage(name: portalSwitch, page: () => const AuthBridgeScreen()),
    GetPage(
      name: accountRestriction,
      page: () {
        final authService = Get.find<AuthService>();
        final details = authService.blockedAccountDetails.value;
        if (details == null) {
          return const LoginScreen();
        }
        return AccountRestrictionScreen(
          details: details,
          onBackToLogin: () {
            authService.clearBlockedAccountPresentation();
            Get.offAllNamed(AppRoutes.auth);
          },
        );
      },
    ),
    GetPage(name: register, page: () => const RegisterScreen()),
    GetPage(name: forgotPassword, page: () => const ForgotPasswordScreen()),
    GetPage(name: resetPassword, page: () => const ResetPasswordScreen()),
    GetPage(name: home, page: () => const MainScreen(initialIndex: 0)),

    GetPage(
      name: main,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return MainScreen(initialIndex: args?['initialIndex'] ?? 0);
      },
    ),

    GetPage(
      name: leagueTeamDraft,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return TeamBuilderScreen(leagueId: args?['leagueId']);
      },
    ),

    // GetPage(name: eplTeamSelection, page: () => const EPLTeamSelectionScreen()), // Deprecated
    GetPage(
      name: teamManagement,
      page: () => const MainScreen(initialIndex: 1),
    ),
    // GetPage(name: fantasyTeamBuilder, page: () => const FantasyTeamBuilderScreen()),
    GetPage(
      name: teamBuilder,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return TeamBuilderScreen(
          selectedTeamId: args?['teamId'],
          selectedTeamName: args?['teamName'],
          bottomNavIndex:
              args?['bottomNavIndex'] ?? 2, // Default to 2 (My Team)
        );
      },
    ),
    GetPage(
      name: teamPreview,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return TeamPreviewScreen(isViewMode: args?['isViewMode'] ?? false);
      },
    ),
    GetPage(
      name: premierLeagueTeams,
      page: () => const PremierLeagueTeamsScreen(),
    ),
    GetPage(name: teamDetails, page: () => const TeamDetailsScreen()),
    GetPage(name: playerDetails, page: () => const PlayerDetailsScreen()),
    GetPage(name: profile, page: () => const MainScreen(initialIndex: 3)),
    GetPage(name: referralInvite, page: () => const InviteScreen()),
    GetPage(name: referralStats, page: () => const MainScreen(initialIndex: 2)),
    GetPage(name: referralNetwork, page: () => const NetworkScreen()),
    GetPage(name: playersList, page: () => const PlayersListScreen()),
    GetPage(
      name: predictions,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return PredictionsScreen(initialIndex: args?['initialIndex'] ?? 0);
      },
    ),
    GetPage(
      name: predictionDashboard,
      page: () => const PredictionDashboardScreen(),
    ),
    GetPage(name: liveMatches, page: () => const LiveMatchUpdatesScreen()),
    GetPage(
      name: seasonWinnerPrediction,
      page: () => const SeasonWinnerPredictionScreen(),
    ),
    GetPage(
      name: weeklyMatchPrediction,
      page: () => const WeeklyMatchPredictionScreen(),
    ),
    GetPage(
      name: fifaBracket,
      page: () => FifaBracketScreen(),
    ),

    GetPage(name: teamStatistics, page: () => const TeamStatisticsScreen()),
    GetPage(name: leagueTable, page: () => const LeagueTableScreen()),
    GetPage(name: leaderboards, page: () => const LeaderboardsScreen()),
    GetPage(
      name: allWeeksRankings,
      page: () => const AllWeeksRankingsScreen(),
      transition: Transition.rightToLeft,
      transitionDuration: const Duration(milliseconds: 300),
    ),
    GetPage(name: teamPerformance, page: () => const TeamPerformanceScreen()),
    GetPage(name: pointsAnalysis, page: () => const PointsAnalysisScreen()),
    GetPage(name: awards, page: () => const AwardsScreen()),
    GetPage(
      name: tutorialOnboarding,
      middlewares: [TutorialOnboardingGuard()],
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return OnboardingTutorialScreen(
          onVideoCompleted: args?['onVideoCompleted'],
          preventBack: args?['preventBack'] == true,
          title: args?['title'] ?? 'Watch Tutorial Video',
          description:
              args?['description'] ??
              'This video shows how to use GoSpeed Hub. We require it so every manager starts on the same page.',
        );
      },
    ),
    GetPage(
      name: tutorialPreview,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return TutorialPreviewScreen(
          title: args?['title'] ?? 'How to Play',
          description:
              args?['description'] ??
              'Watch this short tutorial to learn gameplay basics before you start.',
        );
      },
    ),
    GetPage(name: settings, page: () => const SettingsScreen()),

    // Legal Routes
    GetPage(name: privacyPolicy, page: () => const PrivacyPolicyScreen()),
    GetPage(name: termsOfService, page: () => const TermsOfServiceScreen()),
    GetPage(name: dataDeletion, page: () => const DataDeletionScreen()),

    // Support Routes
    GetPage(name: helpFAQ, page: () => const HelpFAQScreen()),
    GetPage(name: contactSupport, page: () => const ContactSupportScreen()),
    GetPage(name: aboutApp, page: () => const AboutAppScreen()),

    // Team Creation Route
    GetPage(name: teamCreation, page: () => const TeamCreationScreen()),
    GetPage(name: landing, page: () => const LandingPageScreen()),
  ];
}
