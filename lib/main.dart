// import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/auth_service.dart';
import 'services/api_service.dart';
import 'utils/network_config.dart';
import 'services/referral_service.dart';
import 'services/app_launch_service.dart';
import 'services/network_service.dart';
import 'services/presence_service.dart';
import 'services/profile_picture_service.dart';
import 'services/deep_link_service.dart';
import 'services/smart_invite_service.dart';
import 'services/premier_league_service.dart';
import 'services/notification_service.dart';
import 'services/fcm_service.dart';
import 'services/notification_handler.dart';
import 'services/settings_service.dart';
import 'services/points_analysis_service.dart';
import 'services/unified_points_service.dart';
import 'services/direct_firestore_service.dart';
import 'services/gameweek_firestore_service.dart';
import 'services/activity_tracking_service.dart';
import 'services/session_tracking_service.dart';
import 'services/welcome_back_dialog_service.dart';
import 'services/home_service.dart';
import 'services/usage_logging_service.dart';
import 'widgets/usage_logging_navigator_observer.dart';
import 'controllers/firebase_standings_controller.dart';
import 'controllers/home_controller.dart';
import 'controllers/fixtures_controller.dart';
import 'config/app_config.dart';
import 'controllers/team_controller.dart';
import 'controllers/team_management_controller.dart';
import 'controllers/points_controller.dart';
import 'controllers/referral_controller.dart';
import 'controllers/scoring_controller.dart';
import 'controllers/prediction_controller.dart';
import 'controllers/weekly_performance_controller.dart';
import 'controllers/notification_controller.dart';
import 'controllers/settings_controller.dart';
import 'controllers/drafting_points_controller.dart';
import 'controllers/unified_points_controller.dart';
import 'controllers/profile_controller.dart';
import 'controllers/firebase_fantasy_rankings_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
    print('[SUCCESS] Environment variables loaded successfully');
  } catch (e) {
    print('[WARNING] Could not load .env file: $e');
    // Continue anyway - will use fallback values
  }

  // Initialize Firebase first
  try {
    print('[WARNING] [FIREBASE INIT] Starting Firebase initialization...');
    final firebaseStopwatch = Stopwatch()..start();

    // Initialize Firebase first
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // Connect to emulators if in development mode
      if (NetworkConfig.isDevelopment) {
        print(
          '[INFO] [Firebase Init] Development mode detected, connecting to emulators...',
        );
        const String host = 'localhost';
        try {
          await FirebaseAuth.instance.useAuthEmulator(host, 9099);
          FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
          FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
          print('[SUCCESS] [Firebase Init] Connected to Firebase Emulators');
        } catch (e) {
          print('[ERROR] [Firebase Init] Failed to connect to emulators: $e');
        }
      }
    }
    final firebaseInitTime = firebaseStopwatch.elapsedMilliseconds;
    print(
      '[SUCCESS] [Firebase Init] Firebase initialized successfully in ${firebaseInitTime}ms',
    );

    // Firebase App Check removed for now to avoid initialization issues
    print(
      '[WARNING] [Firebase Init] Firebase App Check skipped (will add back later if needed)',
    );

    // Wait a bit to ensure Firebase is fully ready
    print(
      '[LOADING] [Firebase Init] Waiting 500ms for Firebase to be fully ready...',
    );
    await Future.delayed(const Duration(milliseconds: 500));
    print('[SUCCESS] [Firebase Init] Firebase ready delay completed');

    // Initialize Analytics and Crashlytics
    try {
      // Initialize Firebase Analytics
      final analytics = FirebaseAnalytics.instance;
      await analytics.setAnalyticsCollectionEnabled(true);
      print('[SUCCESS] Firebase Analytics initialized and enabled');

      // Set up Crashlytics error handling
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;

      // Pass all uncaught asynchronous errors to Crashlytics
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      print('[SUCCESS] Firebase Analytics and Crashlytics initialized');
    } catch (e) {
      print('[ERROR] Error initializing Analytics/Crashlytics: $e');
    }
  } catch (e) {
    print('[ERROR] Error during Firebase initialization: $e');
    // Continue anyway - some features might not work
  }

  // Initialize local storage
  try {
    await GetStorage.init();
    print('[SUCCESS] GetStorage initialized');
  } catch (e) {
    print('[ERROR] Error initializing GetStorage: $e');
  }

  // Initialize services as singletons (always register these)
  try {
    Get.put(NetworkService(), permanent: true);
    print('[SUCCESS] NetworkService initialized');

    Get.put(AuthService(), permanent: true);
    print('[SUCCESS] AuthService initialized');

    Get.put(PresenceService(), permanent: true);
    print('[SUCCESS] PresenceService initialized');

    Get.put(ApiService(), permanent: true);
    print('[SUCCESS] ApiService initialized');

    Get.put(ReferralService(), permanent: true);
    print('[SUCCESS] ReferralService initialized');

    Get.put(AppLaunchService(), permanent: true);
    print('[SUCCESS] AppLaunchService initialized');

    // Get.put(FixturesController(), permanent: true);
    // print('[SUCCESS] FixturesController initialized');
    // Ensure ProfilePictureService is registered and available
    final profilePictureService = ProfilePictureService();
    Get.put(profilePictureService, permanent: true);
    print('[SUCCESS] ProfilePictureService initialized');

    // Initialize deep link and smart invite services
    final deepLinkService = DeepLinkService();
    Get.put(deepLinkService, permanent: true);
    print('[SUCCESS] DeepLinkService initialized');

    Get.put(SmartInviteService(), permanent: true);
    print('[SUCCESS] SmartInviteService initialized');

    Get.put(PremierLeagueService(), permanent: true);
    print('[SUCCESS] PremierLeagueService initialized');

    Get.put(NotificationService(), permanent: true);
    print('[SUCCESS] NotificationService initialized');

    Get.put(FCMService(), permanent: true);
    print('[SUCCESS] FCMService initialized');

    Get.put(NotificationHandler(), permanent: true);
    print('[SUCCESS] NotificationHandler initialized');

    Get.put(SettingsService(), permanent: true);
    print('[SUCCESS] SettingsService initialized');

    Get.put(PointsAnalysisService(), permanent: true);
    print('[SUCCESS] PointsAnalysisService initialized');

    Get.put(UnifiedPointsService(), permanent: true);
    print('[SUCCESS] UnifiedPointsService initialized');

    Get.put(DirectFirestoreService(), permanent: true);
    print('[SUCCESS] DirectFirestoreService initialized');

    Get.put(GameweekFirestoreService(), permanent: true);
    print('[SUCCESS] GameweekFirestoreService initialized');

    Get.put(SessionTrackingService(), permanent: true);
    print('[SUCCESS] SessionTrackingService initialized');

    Get.put(ActivityTrackingService(), permanent: true);
    print('[SUCCESS] ActivityTrackingService initialized');

    Get.put(WelcomeBackDialogService(), permanent: true);
    print('[SUCCESS] WelcomeBackDialogService initialized');

    Get.put(HomeService(), permanent: true);
    print('[SUCCESS] HomeService initialized');

    Get.put(UsageLoggingService(), permanent: true);
    print('[SUCCESS] UsageLoggingService initialized');

    // Initialize controllers (depend on services) - with individual error handling
    try {
      Get.put(TeamController(), permanent: true);
      print('[SUCCESS] TeamController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize TeamController: $e');
    }

    try {
      Get.put(TeamManagementController(), permanent: true);
      print('[SUCCESS] TeamManagementController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize TeamManagementController: $e');
    }

    try {
      Get.put(PointsController(), permanent: true);
      print('[SUCCESS] PointsController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize PointsController: $e');
    }

    try {
      Get.put(ReferralController(), permanent: true);
      print('[SUCCESS] ReferralController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize ReferralController: $e');
    }

    try {
      Get.put(ScoringController(), permanent: true);
      print('[SUCCESS] ScoringController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize ScoringController: $e');
    }

    try {
      Get.put(PredictionController(), permanent: true);
      print('[SUCCESS] PredictionController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize PredictionController: $e');
    }

    try {
      Get.put(WeeklyPerformanceController(), permanent: true);
      print('[SUCCESS] WeeklyPerformanceController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize WeeklyPerformanceController: $e');
    }

    try {
      Get.put(NotificationController(), permanent: true);
      print('[SUCCESS] NotificationController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize NotificationController: $e');
    }

    try {
      Get.put(SettingsController(), permanent: true);
      print('[SUCCESS] SettingsController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize SettingsController: $e');
    }

    try {
      Get.put(DraftingPointsController(), permanent: true);
      print('[SUCCESS] DraftingPointsController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize DraftingPointsController: $e');
    }

    try {
      Get.put(UnifiedPointsController(), permanent: true);
      print('[SUCCESS] UnifiedPointsController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize UnifiedPointsController: $e');
    }

    try {
      Get.put(ProfileController(), permanent: true);
      print('[SUCCESS] ProfileController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize ProfileController: $e');
    }

    try {
      Get.put(FirebaseFantasyRankingsController(), permanent: true);
      print('[SUCCESS] FirebaseFantasyRankingsController initialized');
    } catch (e) {
      print(
        '[ERROR] Failed to initialize FirebaseFantasyRankingsController: $e',
      );
    }

    try {
      Get.put(FixturesController(), permanent: true);
      print('[SUCCESS] FixturesController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize FixturesController: $e');
    }

    try {
      Get.put(HomeController(), permanent: true);
      print('[SUCCESS] HomeController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize HomeController: $e');
    }

    try {
      Get.put(PointsAnalysisService(), permanent: true);
      print('[SUCCESS] PointsAnalysisService initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize PointsAnalysisService: $e');
    }

    try {
      Get.put(FirebaseStandingsController(), permanent: true);
      print('[SUCCESS] FirebaseStandingsController initialized');
    } catch (e) {
      print('[ERROR] Failed to initialize FirebaseStandingsController: $e');
    }

    // Initialize deep linking system
    _initializeDeepLinking(deepLinkService);

    // Initialize team state after all controllers are ready
    try {
      final teamController = Get.find<TeamController>();
      teamController.initializeTeamState();
      print('[SUCCESS] TeamController state initialization started');
    } catch (e) {
      print('[ERROR] Failed to initialize TeamController state: $e');
    }

    print('[SUCCESS] All services and controllers initialized successfully');
  } catch (e) {
    print('[ERROR] Error during service initialization: $e');
    // Try to register at least the essential services
    try {
      Get.put(AuthService(), permanent: true);
      print('[SUCCESS] AuthService registered as fallback');
    } catch (fallbackError) {
      print('[ERROR] Critical: Could not register AuthService: $fallbackError');
    }
  }

  runApp(const MyApp());
}

/// Initialize deep linking system
void _initializeDeepLinking(DeepLinkService deepLinkService) {
  print('[DEEPLINKING] Initializing deep linking system...');

  try {
    // TODO: Add Firebase Dynamic Links initialization here
    // For now, we'll just log that the service is ready

    print('[DEEPLINKING] Deep linking system initialized');
    print('[DEEPLINKING] Custom scheme: ${AppConfig.customScheme}');
    print('[DEEPLINKING] Web landing page: ${AppConfig.webLandingPageUrl}');

    // Test the deep linking service
    deepLinkService.testDeepLinking();
  } catch (e) {
    print('[ERROR] Error initializing deep linking: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Initial theme setup (SettingsController.themeMode will update via Get.changeThemeMode)
    final SettingsController settingsController =
        Get.find<SettingsController>();
    final themeMode = settingsController.currentTheme == 'light'
        ? ThemeMode.light
        : ThemeMode.dark;

    print('[INFO] App initial theme mode: $themeMode');

    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GoSpeed Hub',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      // Fixed English locale per request; intl switching removed for now
      translations: AppTranslations(),
      locale: const Locale('en'),
      fallbackLocale: const Locale('en'),
      initialRoute: AppRoutes.splash,
      getPages: AppRoutes.routes,
      // Automatically track screen views with Firebase Analytics and usage logging
      navigatorObservers: [
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
        UsageLoggingNavigatorObserver(),
      ],
    );
  }
}

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en': {
      // Forgot password
      'forgot_title': 'Forgot password',
      'forgot_subtitle': 'Enter your email and we will send you a reset link.',
      'forgot_send': 'Send reset link',
      'forgot_cta': 'Forgot Password?',
      'email_label': 'Email',
      'please_fill_fields': 'Please fill in all fields',
      'passwords_do_not_match': 'Passwords do not match',
      'current_password': 'Current password',
      'new_password': 'New password',
      'confirm_password': 'Confirm password',
      'profile_title': 'Profile',
      'profile_no_name': 'No name set',
      'profile_no_email': 'No email',
      'profile_account': 'Account',
      'profile_edit_name': 'Edit display name',
      'profile_email': 'Email',
      'profile_change_password': 'Change password',
      'profile_about': 'About',
      'profile_about_desc': 'Fantora is your global fantasy football league.',
      'logout_title': 'Logout',
      'logout_confirm': 'Are you sure you want to log out?',
      'logout': 'Logout',
      'cancel': 'Cancel',
      'save': 'Save',
      'profile_name_hint': 'Enter your display name',
      'profile_updated': 'Updated',
      'profile_name_updated': 'Display name updated successfully',
      'profile_security': 'Security',
      'profile_password_flow_hint':
          'Password reset is available via your sign-in method.',
      'profile_delete_account': 'Delete Account',
      'profile_delete_account_warning': 'This action cannot be undone',
      'profile_delete_account_title': 'Delete Account',
      'profile_delete_account_message':
          'Are you sure you want to permanently delete your account? This action cannot be undone.',
      'profile_delete_account_data_warning': 'This will permanently delete:',
      'profile_delete_account_data_list':
          '• Your profile and personal information\n• All your fantasy teams\n• All your league memberships\n• All your referral data and points\n• All your predictions\n• All your account history',
      'profile_delete_account_confirm': 'Delete Account',
    },
    // Non-English locales removed per request for now
  };
}
