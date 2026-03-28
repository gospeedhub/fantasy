import 'dart:async';
import 'dart:ui';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' as foundation; // Use prefix to avoid Tristate/SemanticsRole collision
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:get_storage/get_storage.dart';
// import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/admin/admin_services_init.dart';
import 'services/usage_logging_service.dart';
import 'widgets/usage_logging_navigator_observer.dart';
import 'config/app_config.dart';
import 'utils/app_logger.dart';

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

      // Environment variables are now handled via --dart-define for security
      /*
      try {
        await dotenv.load(fileName: ".env");
        AppLogger.success('Environment variables loaded');
      } catch (e) {
        AppLogger.warning('Could not load .env file: $e');
      }
      */

      // Initialize Firebase
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        AppLogger.success('Firebase initialized');

        // Connect to emulators if enabled
        if (AppConfig.useEmulators) {
          const String host = 'localhost';
          AppLogger.warning('Connecting to Firebase Emulators at $host');
          
          try {
            FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
            await FirebaseAuth.instance.useAuthEmulator(host, 9099);
            FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
            FirebaseStorage.instance.useStorageEmulator(host, 9199);
            AppLogger.success('Successfully connected to all emulators');
          } catch (e) {
            AppLogger.error('Error connecting to emulators: $e');
          }
        }

        // Initialize Analytics and Crashlytics (Guarded for Web)
        if (!foundation.kIsWeb) {
          final analytics = FirebaseAnalytics.instance;
          await analytics.setAnalyticsCollectionEnabled(true);

          FlutterError.onError =
              FirebaseCrashlytics.instance.recordFlutterFatalError;
          PlatformDispatcher.instance.onError = (error, stack) {
            FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
            return true;
          };
        }
      } catch (e) {
        AppLogger.error('Error during Firebase initialization: $e');
      }

      // Initialize local storage
      try {
        await GetStorage.init();
        AppLogger.success('GetStorage initialized');
      } catch (e) {
        AppLogger.error('Error initializing GetStorage: $e');
      }

      // Initialize admin services
      initializeAdminServices();
      AppLogger.success('Admin services initialized');

      // Initialize Usage Logging Service
      Get.put(UsageLoggingService(), permanent: true);
      AppLogger.success('UsageLoggingService initialized');

      runApp(const AdminPanelApp());
    },
    (Object error, StackTrace stack) {
      if (AppConfig.enableDebugLogging) {
        debugPrint('Uncaught error in zoned region: $error');
        debugPrint(stack.toString());
      }
      if (!foundation.kIsWeb) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      }
    },
    zoneSpecification: ZoneSpecification(
      print: (Zone self, ZoneDelegate parent, Zone zone, String message) {
        // Only allow prints if debug logging is enabled
        if (AppConfig.enableDebugLogging) {
          parent.print(zone, message);
        }
      },
    ),
  );
}

class AdminPanelApp extends StatelessWidget {
  const AdminPanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppConfig.appName,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      initialRoute: AppRoutes.adminLogin,
      getPages: AppRoutes.routes,
      // Add navigator observers for Firebase Analytics + Usage Logging
      navigatorObservers: [
        if (!foundation.kIsWeb) FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
        UsageLoggingNavigatorObserver(),
      ],
    );
  }
}
