import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/admin/admin_services_init.dart';
import 'services/usage_logging_service.dart';
import 'widgets/usage_logging_navigator_observer.dart';
import 'config/app_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
    print('[SUCCESS] Environment variables loaded');
  } catch (e) {
    print('[WARNING] Could not load .env file: $e');
  }

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('[SUCCESS] Firebase initialized');

    // Initialize Analytics and Crashlytics
    final analytics = FirebaseAnalytics.instance;
    await analytics.setAnalyticsCollectionEnabled(true);

    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    print('[ERROR] Error during Firebase initialization: $e');
  }

  // Initialize local storage
  try {
    await GetStorage.init();
    print('[SUCCESS] GetStorage initialized');
  } catch (e) {
    print('[ERROR] Error initializing GetStorage: $e');
  }

  // Initialize admin services
  initializeAdminServices();
  print('[SUCCESS] Admin services initialized');

  // Initialize Usage Logging Service
  Get.put(UsageLoggingService(), permanent: true);
  print('[SUCCESS] UsageLoggingService initialized');

  runApp(const AdminPanelApp());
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
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
        UsageLoggingNavigatorObserver(),
      ],
    );
  }
}
