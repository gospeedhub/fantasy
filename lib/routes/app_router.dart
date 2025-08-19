import 'package:get/get.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/fantasy/fantasy_team_builder_screen.dart';
import '../screens/fantasy/team_preview_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../widgets/auth_wrapper.dart';
import '../screens/league/league_onboarding_screen.dart';
import '../screens/league/league_dashboard_screen.dart';
import '../screens/referral/invite_screen.dart';
import '../screens/referral/referral_stats_screen.dart';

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
  static const fantasyTeamBuilder = '/fantasy-team-builder';
  static const teamPreview = '/team-preview';
  static const profile = '/profile';
  static const auth = '/auth';
  static const referralInvite = '/referral/invite';
  static const referralStats = '/referral/stats';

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
    GetPage(name: fantasyTeamBuilder, page: () => const FantasyTeamBuilderScreen()),
    GetPage(name: teamPreview, page: () => const TeamPreviewScreen()),
    GetPage(name: profile, page: () => const ProfileScreen()),
    GetPage(name: referralInvite, page: () => const InviteScreen()),
    GetPage(name: referralStats, page: () => const ReferralStatsScreen()),
  ];
}
