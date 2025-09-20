import 'package:get/get.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/home/home_screen.dart';

import '../screens/fantasy_team/team_builder_screen.dart';
import '../screens/fantasy_team/team_preview_screen.dart';
import '../screens/premier_league/premier_league_teams_screen.dart';
import '../screens/premier_league/team_details_screen.dart';
import '../screens/premier_league/player_details_screen.dart';
import '../screens/premier_league/league_table_screen.dart';
import '../screens/leaderboards/leaderboards_screen.dart';
import '../screens/leaderboards/all_weeks_rankings_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../widgets/auth_wrapper.dart';

import '../screens/referral/invite_screen.dart';
import '../screens/referral/referral_stats_screen.dart';
import '../screens/scoring/players_list_screen.dart';

import '../screens/predictions/prediction_dashboard_screen.dart';
import '../screens/predictions/predictions_screen.dart';
import '../screens/predictions/live_match_updates_screen.dart';
import '../screens/predictions/season_winner_prediction_screen.dart';
import '../screens/predictions/weekly_match_prediction_screen.dart';

import '../screens/fantasy_team/team_statistics_screen.dart';
import '../screens/league/epl_team_selection_screen.dart';
import '../screens/fantasy_team/team_management_screen.dart';
import '../screens/team_performance/team_performance_screen.dart';
import '../screens/awards/awards_screen.dart';

import '../screens/main/main_screen.dart';
import '../screens/points/points_analysis_screen.dart';

class AppRoutes {
  static const splash = '/';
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
  static const auth = '/auth';
  static const referralInvite = '/referral/invite';
  static const referralStats = '/referral/stats';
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

  static const teamPerformance = '/team-performance';
  static const pointsAnalysis = '/points-analysis';
  static const awards = '/awards';

  static const main = '/main';

  static final routes = [
    GetPage(name: splash, page: () => const SplashScreen()),
    GetPage(name: onboarding, page: () => const OnboardingScreen()),
    GetPage(name: auth, page: () => const AuthWrapper()),
    GetPage(name: login, page: () => const LoginScreen()),
    GetPage(name: register, page: () => const RegisterScreen()),
    GetPage(name: forgotPassword, page: () => const ForgotPasswordScreen()),
    GetPage(name: resetPassword, page: () => const ResetPasswordScreen()),
    GetPage(name: home, page: () => const HomeScreen()),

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

    GetPage(name: eplTeamSelection, page: () => const EPLTeamSelectionScreen()),
    GetPage(name: teamManagement, page: () => const TeamManagementScreen()),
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
    GetPage(name: profile, page: () => const ProfileScreen()),
    GetPage(name: referralInvite, page: () => const InviteScreen()),
    GetPage(name: referralStats, page: () => const ReferralStatsScreen()),
    GetPage(name: playersList, page: () => const PlayersListScreen()),
    GetPage(name: predictions, page: () => const PredictionsScreen()),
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
  ];
}
