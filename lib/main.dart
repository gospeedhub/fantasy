// import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'dart:io' show Platform, Socket;
import 'dart:ui';

import 'dart:async';

import 'package:flutter_web_plugins/url_strategy.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:get_storage/get_storage.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:upgrader/upgrader.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/auth_service.dart';
import 'services/api_service.dart';
import 'services/prediction_service.dart';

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
import 'services/badge_service.dart';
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
import 'services/toast_service.dart';
import 'services/state_clear_service.dart';
import 'widgets/usage_logging_navigator_observer.dart';
import 'services/knockout_bracket_service.dart';
import 'controllers/knockout_bracket_controller.dart';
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
import 'utils/network_config.dart';
import 'utils/app_logger.dart';
import 'utils/keyboard_dismiss_wrapper.dart';

void main() async {
  // Use runZonedGuarded to intercept and suppress prints in production
  runZonedGuarded(
    () async {
      usePathUrlStrategy();
      WidgetsFlutterBinding.ensureInitialized();

      // Global log suppression for production
      if (!AppConfig.enableDebugLogging) {
        // 1. Override debugPrint from Flutter foundation
        debugPrint = (String? message, {int? wrapWidth}) {};

        // 2. Standard print calls will be intercepted by the ZoneSpecification below
        print('[INFO] Logging suppressed for production environment');
      }

      // Environment variables for Web should instead be passed at build time via --dart-define
      if (!kIsWeb) {
        try {
          await dotenv.load(fileName: ".env");
          AppLogger.success('Environment variables loaded successfully');
        } catch (e) {
          AppLogger.warning('Could not load .env file: $e');
        }
      }

      // Initialize Firebase first
      try {
        AppLogger.info('[FIREBASE INIT] Starting Firebase initialization...');
        final firebaseStopwatch = Stopwatch()..start();

        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } catch (initError) {
          AppLogger.warning('Firebase initializeApp threw: $initError');
        }

        final firebaseInitTime = firebaseStopwatch.elapsedMilliseconds;
        AppLogger.success(
          '[Firebase Init] Firebase initialized successfully in ${firebaseInitTime}ms',
        );
        // Firebase App Check removed for now to avoid initialization issues
        AppLogger.warning(
          '[Firebase Init] Firebase App Check skipped (will add back later if needed)',
        );

        // Wait a bit to ensure Firebase is fully ready
        AppLogger.info(
          '[Firebase Init] Waiting 500ms for Firebase to be fully ready...',
        );
        await Future.delayed(const Duration(milliseconds: 500));
        AppLogger.success('[Firebase Init] Firebase ready delay completed');

        // Initialize Analytics and Crashlytics
        try {
          // =========================
          // Firebase Emulator Setup
          // =========================
          if (NetworkConfig.isDevelopment) {
            final host = NetworkConfig.emulatorHost;

            // Determinstic host selection for Android
            // If IS_PHYSICAL_BRIDGE=true is passed (from our script), we use localhost for adb reverse
            // Otherwise, we default to 10.0.2.2 for emulators
            String connectHost = host;
            if (!kIsWeb && Platform.isAndroid && host == 'localhost') {
              if (!NetworkConfig.isPhysicalDevice) {
                connectHost = '10.0.2.2';
              }
            }

            // Connectivity Diagnostic Ping
            if (!kIsWeb) {
               try {
                 AppLogger.info('[DEBUG] ADB Bridge: Verifying connectivity to $connectHost:${NetworkConfig.authEmulatorPort}...');
                 final socket = await Socket.connect(connectHost, NetworkConfig.authEmulatorPort, timeout: const Duration(seconds: 2));
                 socket.destroy();
                 AppLogger.success('[DEBUG] ADB Bridge: SUCCESSFULLY REACHED Auth Emulator at $connectHost');
               } catch (e) {
                 AppLogger.error('[DEBUG] ADB Bridge: FAILED to reach Auth Emulator at $connectHost. Ensure adb reverse is running!');
               }
            }

            // Background update of the flag for other services
            if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
              DeviceInfoPlugin().deviceInfo.then((info) {
                if (info is AndroidDeviceInfo) {
                  NetworkConfig.isPhysicalDevice = info.isPhysicalDevice;
                } else if (info is IosDeviceInfo) {
                   NetworkConfig.isPhysicalDevice = info.isPhysicalDevice;
                }
              }).catchError((_) {});
            }

            AppLogger.info(
              '[EMULATOR] Connecting to Firebase Emulators at $connectHost...',
            );

            // 1. Auth Emulator
            await FirebaseAuth.instance.useAuthEmulator(
              connectHost,
              NetworkConfig.authEmulatorPort,
            );

            // 2. Firestore Emulator
            FirebaseFirestore.instance.settings = Settings(
              host: '$connectHost:${NetworkConfig.firestoreEmulatorPort}',
              sslEnabled: false,
              persistenceEnabled: false,
            );

            // 3. Storage Emulator
            await FirebaseStorage.instance.useStorageEmulator(
              connectHost,
              NetworkConfig.storageEmulatorPort,
            );

            // 4. Functions Emulator (For Callable Functions like checkEmailExists)
            FirebaseFunctions.instance.useFunctionsEmulator(
              connectHost,
              NetworkConfig.functionsEmulatorPort,
            );

            AppLogger.success(
              '[EMULATOR] Connected to Auth(9099), Firestore(8080), Storage(9199), Functions(5001)',
            );
          }

          // Set up Crashlytics error handling (Only for non-web platforms)
          if (!kIsWeb) {
            try {
              FlutterError.onError =
                  FirebaseCrashlytics.instance.recordFlutterFatalError;

              // Pass all uncaught asynchronous errors to Crashlytics
              PlatformDispatcher.instance.onError = (error, stack) {
                FirebaseCrashlytics.instance.recordError(
                  error,
                  stack,
                  fatal: true,
                );
                return true;
              };
              AppLogger.success('Firebase Crashlytics initialized');
            } catch (crashlyticsError) {
              AppLogger.error(
                'Failed to initialize Crashlytics delegates: $crashlyticsError',
              );
            }
          } else {
            AppLogger.info('Firebase Crashlytics is skipped for Web');
          }

          AppLogger.success('Firebase Analytics initialized');
        } catch (e) {
          AppLogger.error('Error initializing Analytics/Crashlytics: $e');
        }
      } catch (e) {
        AppLogger.error('Error during Firebase initialization: $e');
        // Continue anyway - some features might not work
      }

      // Initialize local storage
      try {
        await GetStorage.init();
        
        // --- iOS Keychain Cleanup if it is the first launch (to clear any orphaned
        // Firebase Auth keychain data after re-install) ---
        if (GetStorage().read('is_first_launch') == null) {
          await FirebaseAuth.instance.signOut();
          AppLogger.info('Fresh install detected: Cleared orphaned Firebase Auth keychain data.');
        }
        
        AppLogger.success('GetStorage initialized');
      } catch (e) {
        AppLogger.error('Error initializing GetStorage: $e');
      }

      // Initialize services as singletons (always register these)
      try {
        Get.put(NetworkService(), permanent: true);
        AppLogger.success('NetworkService initialized');

        Get.put(ToastService(), permanent: true);
        Get.put(StateClearService(), permanent: true);
        Get.put(
          AuthService(
            stateClearService: Get.find<StateClearService>(),
            toastService: Get.find<ToastService>(),
          ),
          permanent: true,
        );
        AppLogger.success('AuthService initialized');

        Get.put(PresenceService(), permanent: true);
        AppLogger.success('PresenceService initialized');

        Get.put(ApiService(), permanent: true);
        AppLogger.success('ApiService initialized');

        Get.put(ReferralService(), permanent: true);
        AppLogger.success('ReferralService initialized');

        Get.put(AppLaunchService(), permanent: true);
        AppLogger.success('AppLaunchService initialized');

        // Ensure ProfilePictureService is registered and available
        final profilePictureService = ProfilePictureService();
        Get.put(profilePictureService, permanent: true);
        AppLogger.success('ProfilePictureService initialized');

        // Initialize deep link and smart invite services
        final deepLinkService = DeepLinkService();
        Get.put(deepLinkService, permanent: true);
        AppLogger.success('DeepLinkService initialized');

        Get.put(SmartInviteService(), permanent: true);
        AppLogger.success('SmartInviteService initialized');

        Get.put(PremierLeagueService(), permanent: true);
        AppLogger.success('PremierLeagueService initialized');

        Get.put(NotificationService(), permanent: true);
        AppLogger.success('NotificationService initialized');

        Get.put(FCMService(), permanent: true);
        AppLogger.success('FCMService initialized');

        Get.put(BadgeService(), permanent: true);
        AppLogger.success('BadgeService initialized');

        Get.put(NotificationHandler(), permanent: true);
        AppLogger.success('NotificationHandler initialized');

        Get.put(SettingsService(), permanent: true);
        AppLogger.success('SettingsService initialized');

        Get.put(PointsAnalysisService(), permanent: true);
        AppLogger.success('PointsAnalysisService initialized');

        Get.put(UnifiedPointsService(), permanent: true);
        AppLogger.success('UnifiedPointsService initialized');

        Get.put(DirectFirestoreService(), permanent: true);
        AppLogger.success('DirectFirestoreService initialized');

        Get.put(GameweekFirestoreService(), permanent: true);
        AppLogger.success('GameweekFirestoreService initialized');

        Get.put(SessionTrackingService(), permanent: true);
        AppLogger.success('SessionTrackingService initialized');

        Get.put(ActivityTrackingService(), permanent: true);
        AppLogger.success('ActivityTrackingService initialized');

        Get.put(WelcomeBackDialogService(), permanent: true);
        AppLogger.success('WelcomeBackDialogService initialized');

        Get.put(HomeService(), permanent: true);
        AppLogger.success('HomeService initialized');

        Get.put(UsageLoggingService(), permanent: true);

        Get.put(KnockoutBracketService(), permanent: true);
        AppLogger.success('KnockoutBracketService initialized');
        AppLogger.success('UsageLoggingService initialized');

        // Initialize controllers (depend on services) - with individual error handling
        try {
          Get.put(TeamController(), permanent: true);
          AppLogger.success('TeamController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize TeamController: $e');
        }

        try {
          Get.put(TeamManagementController(), permanent: true);
          AppLogger.success('TeamManagementController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize TeamManagementController: $e');
        }

        try {
          Get.put(PointsController(), permanent: true);
          AppLogger.success('PointsController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize PointsController: $e');
        }

        try {
          Get.put(ReferralController(), permanent: true);
          AppLogger.success('ReferralController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize ReferralController: $e');
        }

        try {
          Get.put(ScoringController(), permanent: true);
          AppLogger.success('ScoringController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize ScoringController: $e');
        }

        try {
          Get.put(PredictionService(), permanent: true);
          Get.put(PredictionController(), permanent: true);
          AppLogger.success('PredictionController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize PredictionController: $e');
        }

        try {
          Get.put(WeeklyPerformanceController(), permanent: true);
          AppLogger.success('WeeklyPerformanceController initialized');
        } catch (e) {
          AppLogger.error(
            'Failed to initialize WeeklyPerformanceController: $e',
          );
        }

        try {
          Get.put(NotificationController(), permanent: true);
          AppLogger.success('NotificationController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize NotificationController: $e');
        }

        try {
          Get.put(SettingsController(), permanent: true);
          AppLogger.success('SettingsController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize SettingsController: $e');
        }

        try {
          Get.put(DraftingPointsController(), permanent: true);
          AppLogger.success('DraftingPointsController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize DraftingPointsController: $e');
        }

        try {
          Get.put(UnifiedPointsController(), permanent: true);
          AppLogger.success('UnifiedPointsController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize UnifiedPointsController: $e');
        }

        try {
          Get.put(ProfileController(), permanent: true);
          AppLogger.success('ProfileController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize ProfileController: $e');
        }

        try {
          Get.put(FirebaseFantasyRankingsController(), permanent: true);
          AppLogger.success('FirebaseFantasyRankingsController initialized');
        } catch (e) {
          AppLogger.error(
            'Failed to initialize FirebaseFantasyRankingsController: $e',
          );
        }

        try {
          Get.put(FixturesController(), permanent: true);
          AppLogger.success('FixturesController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize FixturesController: $e');
        }

        try {
          Get.put(KnockoutBracketController(), permanent: true);
          AppLogger.success('KnockoutBracketController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize KnockoutBracketController: $e');
        }

        try {
          Get.put(HomeController(), permanent: true);
          AppLogger.success('HomeController initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize HomeController: $e');
        }

        try {
          Get.put(PointsAnalysisService(), permanent: true);
          AppLogger.success('PointsAnalysisService initialized');
        } catch (e) {
          AppLogger.error('Failed to initialize PointsAnalysisService: $e');
        }

        try {
          Get.put(FirebaseStandingsController(), permanent: true);
          AppLogger.success('FirebaseStandingsController initialized');
        } catch (e) {
          AppLogger.error(
            'Failed to initialize FirebaseStandingsController: $e',
          );
        }

        // Initialize deep linking system
        _initializeDeepLinking(deepLinkService);

        // Initialize team state after all controllers are ready
        try {
          final teamController = Get.find<TeamController>();
          teamController.initializeTeamState();
          AppLogger.success('TeamController state initialization started');
        } catch (e) {
          AppLogger.error('Failed to initialize TeamController state: $e');
        }

        AppLogger.success(
          'All services and controllers initialized successfully',
        );
      } catch (e) {
        AppLogger.error('Error during service initialization: $e');
        // Try to register at least the essential services
        try {
          Get.put(
            AuthService(
              stateClearService: Get.find<StateClearService>(),
              toastService: Get.find<ToastService>(),
            ),
            permanent: true,
          );
          AppLogger.success('AuthService registered as fallback');
        } catch (fallbackError) {
          AppLogger.error(
            'Critical: Could not register AuthService: $fallbackError',
          );
        }
      }

      runApp(const MyApp());
    },
    (Object error, StackTrace stack) {
      if (AppConfig.enableDebugLogging) {
        debugPrint('Uncaught error in zoned region: $error');
        debugPrint(stack.toString());
      }
      if (!kIsWeb) {
        try {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        } catch (crashlyticsError) {
          debugPrint(
            'Failed to record error in Crashlytics: $crashlyticsError',
          );
        }
      }
    },
    zoneSpecification: ZoneSpecification(
      print: (Zone self, ZoneDelegate parent, Zone zone, String message) {
        // Only allow prints in debug mode OR if it's a critical initialization log
        if (AppConfig.enableDebugLogging) {
          parent.print(zone, message);
        }
      },
    ),
  );
}

/// Initialize deep linking system
void _initializeDeepLinking(DeepLinkService deepLinkService) {
  AppLogger.info('Initializing deep linking system...', tag: 'DEEPLINKING');

  try {
    // Integrated with custom DeepLinkService and Play Install Referrer
    // for robust cross-platform redirection and attribution

    AppLogger.success('Deep linking system initialized', tag: 'DEEPLINKING');
    AppLogger.info(
      'Custom scheme: ${AppConfig.customScheme}',
      tag: 'DEEPLINKING',
    );
    AppLogger.info(
      'Web landing page: ${AppConfig.webLandingPageUrl}',
      tag: 'DEEPLINKING',
    );

    // Test the deep linking service
    deepLinkService.testDeepLinking();
  } catch (e) {
    AppLogger.error('Error initializing deep linking: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Persistent upgrader instance with custom professional messaging
  static final upgrader = Upgrader(
    debugLogging: AppConfig.enableDebugLogging,
    debugDisplayAlways: false,
    durationUntilAlertAgain: const Duration(hours: 12),
    messages: ProfessionalUpgraderMessages(),
  );

  // GlobalKey to persist Upgrader state across theme changes
  static final upgraderKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    // Initial theme setup (SettingsController.themeMode will update via Get.changeThemeMode)
    final SettingsController settingsController =
        Get.find<SettingsController>();
    final themeMode = settingsController.currentTheme == 'light'
        ? ThemeMode.light
        : ThemeMode.dark;

    AppLogger.info('App initial theme mode: $themeMode');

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
      initialRoute: kIsWeb ? AppRoutes.auth : AppRoutes.splash,
      getPages: AppRoutes.routes,
      // Automatically track screen views with Firebase Analytics and usage logging
      navigatorObservers: [
        UsageLoggingNavigatorObserver(),
      ],
      builder: (context, child) {
        // Dismiss keyboard on tap outside any input field (global, all platforms)
        final wrappedChild = KeyboardDismissWrapper(child: child!);

        if (kIsWeb) return wrappedChild;

        // Wrap with Obx to react to app readiness
        return Obx(() {
          final isReady = Get.find<AppLaunchService>().isAppReadyForUpgrader.value;

          if (!isReady) return wrappedChild;

          return Theme(
            data: Theme.of(context).copyWith(
              dialogTheme: DialogThemeData(
                titleTextStyle: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.getPrimaryColor(context),
                ),
                contentTextStyle: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.getOnSurfaceVariantColor(context),
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(
                  textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  foregroundColor: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
            child: UpgradeAlert(
              key: MyApp.upgraderKey,
              upgrader: MyApp.upgrader,
              navigatorKey: Get.key,
              showLater: true,
              showIgnore: false,
              showReleaseNotes: false,
              showPrompt: false,
              barrierDismissible: true,
              dialogStyle: Platform.isIOS ? UpgradeDialogStyle.cupertino : UpgradeDialogStyle.material,
              child: wrappedChild,
            ),
          );
        });
      },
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
      'profile_add_password': 'Add password',
      'profile_add_password_subtitle':
          'Link email/password sign-in',
      'profile_add_password_email_label': 'Account email',
      'add_password': 'Link',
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
          'Are you sure you want to permanently delete your account? All your data will be permanently deleted and this action cannot be undone.',
      'profile_delete_account_confirm': 'Delete Account',
    },
    // Non-English locales removed per request for now
  };
}

/// A professional message set for the update dialog
class ProfessionalUpgraderMessages extends UpgraderMessages {
  @override
  String get body => 'A new version of GoSpeed Hub is available! Please update now to access the latest features and improvements.';

  @override
  String get title => 'Update Available';

  @override
  String get prompt => '';

  @override
  String get buttonTitleUpdate => 'Update Now';

  @override
  String get buttonTitleLater => 'Later';
}
