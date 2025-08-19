import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/auth_service.dart';
import 'services/referral_service.dart';
import 'services/app_launch_service.dart';
import 'package:flutter/material.dart' show Locale; // ensure Locale is available
import 'controllers/team_controller.dart';
import 'controllers/app_state_controller.dart';
import 'controllers/points_controller.dart';
import 'controllers/referral_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
    print('✅ Environment variables loaded successfully');
  } catch (e) {
    print('⚠️ Could not load .env file: $e');
    // Continue anyway - will use fallback values
  }
  
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('✅ Firebase initialized successfully');
  } catch (e) {
    print('❌ Firebase initialization failed: $e');
    // Continue anyway - some features might not work
  }
  
  try {
    // Initialize local storage first
    await GetStorage.init();
    print('✅ GetStorage initialized');
    
    // Initialize services as singletons first
    Get.put(AuthService(), permanent: true);
    print('✅ AuthService initialized');
    
    Get.put(ReferralService(), permanent: true);
    print('✅ ReferralService initialized');
    
    Get.put(AppLaunchService(), permanent: true);
    print('✅ AppLaunchService initialized');
    
    // Initialize controllers (depend on services)
    Get.put(TeamController(), permanent: true);
    print('✅ TeamController initialized');
    
    Get.put(AppStateController(), permanent: true);
    print('✅ AppStateController initialized');
    
    Get.put(PointsController(), permanent: true);
    print('✅ PointsController initialized');
    
    Get.put(ReferralController(), permanent: true);
    print('✅ ReferralController initialized');
    
    print('✅ All services and controllers initialized successfully');
  } catch (e) {
    print('❌ Error during initialization: $e');
    // Continue anyway - some features might not work
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fantora',
      theme: AppTheme.lightTheme,
      // Fixed English locale per request; intl switching removed for now
      translations: AppTranslations(),
      locale: const Locale('en'),
      fallbackLocale: const Locale('en'),
      initialRoute: AppRoutes.splash,
      getPages: AppRoutes.routes,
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
          'profile_password_flow_hint': 'Password reset is available via your sign-in method.',
        },
        // Non-English locales removed per request for now
      };
}
