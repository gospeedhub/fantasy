import 'package:get/get.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/home/home_screen.dart';

import '../screens/fantasy/team_builder_screen.dart';
import '../screens/fantasy/team_preview_screen.dart';
import '../screens/premier_league/premier_league_teams_screen.dart';
import '../screens/premier_league/team_details_screen.dart';
import '../screens/premier_league/player_details_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../widgets/auth_wrapper.dart';
import '../screens/league/league_onboarding_screen.dart';
import '../screens/league/league_dashboard_screen.dart';
import '../screens/league/league_creation_screen.dart';
import '../screens/league/league_join_screen.dart';

import '../screens/referral/invite_screen.dart';
import '../screens/referral/referral_stats_screen.dart';
import '../screens/scoring/players_list_screen.dart';

import '../screens/predictions/prediction_dashboard_screen.dart';
import '../screens/predictions/season_winner_prediction_screen.dart';
import '../screens/predictions/weekly_match_prediction_screen.dart';
import '../screens/league/league_details_screen.dart';
import '../screens/fantasy/team_statistics_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const home = '/home';
  static const leagueOnboarding = '/league-onboarding';
  static const league = '/league';
  static const leagueCreation = '/league/create';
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
  static const predictionDashboard = '/predictions/dashboard';
  static const seasonWinnerPrediction = '/predictions/season-winner';
  static const weeklyMatchPrediction = '/predictions/weekly-match';
  static const leagueDetails = '/league/details';
  static const teamStatistics = '/team-statistics';

  static final routes = [
    GetPage(name: splash, page: () => const SplashScreen()),
    GetPage(name: onboarding, page: () => const OnboardingScreen()),
    GetPage(name: auth, page: () => const AuthWrapper()),
    GetPage(name: login, page: () => const LoginScreen()),
    GetPage(name: register, page: () => const RegisterScreen()),
    GetPage(name: forgotPassword, page: () => const ForgotPasswordScreen()),
    GetPage(name: resetPassword, page: () => const ResetPasswordScreen()),
    GetPage(name: home, page: () => const HomeScreen()),
    GetPage(name: leagueOnboarding, page: () => const LeagueOnboardingScreen()),
    GetPage(name: league, page: () => const LeagueDashboardScreen()),
    GetPage(name: leagueCreation, page: () => const LeagueCreationScreen()),
    GetPage(name: leagueJoin, page: () => const LeagueJoinScreen()),
    GetPage(name: leagueTeamDraft, page: () {
      final args = Get.arguments as Map<String, dynamic>?;
      return TeamBuilderScreen(
        leagueId: args?['leagueId'],
      );
    }),
    // GetPage(name: fantasyTeamBuilder, page: () => const FantasyTeamBuilderScreen()),
            GetPage(name: teamBuilder, page: () => const TeamBuilderScreen()),
    GetPage(name: teamPreview, page: () => const TeamPreviewScreen()),
    GetPage(name: premierLeagueTeams, page: () => const PremierLeagueTeamsScreen()),
    GetPage(name: teamDetails, page: () => const TeamDetailsScreen()),
    GetPage(name: playerDetails, page: () => const PlayerDetailsScreen()),
    GetPage(name: profile, page: () => const ProfileScreen()),
    GetPage(name: referralInvite, page: () => const InviteScreen()),
    GetPage(name: referralStats, page: () => const ReferralStatsScreen()),
            GetPage(name: playersList, page: () => const PlayersListScreen()),
    GetPage(name: predictionDashboard, page: () {
      final args = Get.arguments as Map<String, dynamic>?;
      return PredictionDashboardScreen(
        leagueId: args?['leagueId'] ?? '',
        leagueName: args?['leagueName'] ?? '',
      );
    }),
    GetPage(name: seasonWinnerPrediction, page: () {
      final args = Get.arguments as Map<String, dynamic>?;
      return SeasonWinnerPredictionScreen(
        leagueId: args?['leagueId'] ?? '',
        leagueName: args?['leagueName'] ?? '',
      );
    }),
    GetPage(name: weeklyMatchPrediction, page: () {
      final args = Get.arguments as Map<String, dynamic>?;
      return WeeklyMatchPredictionScreen(
        leagueId: args?['leagueId'] ?? '',
        leagueName: args?['leagueName'] ?? '',
      );
    }),
    GetPage(name: leagueDetails, page: () => const LeagueDetailsScreen()),
    GetPage(name: teamStatistics, page: () => const TeamStatisticsScreen()),
  ];
}
