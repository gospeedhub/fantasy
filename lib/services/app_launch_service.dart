import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart'; // Add kIsWeb
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../routes/app_router.dart'; // Add AppRoutes

class AppLaunchService extends GetxController {
  static const String isFirstLaunchKey = 'is_first_launch';
  static const String hasCompletedOnboardingKey = 'has_completed_onboarding';

  final GetStorage _box;
  
  AppLaunchService({GetStorage? storage}) : _box = storage ?? GetStorage();

  final RxBool isFirstLaunch = true.obs;
  final RxBool hasCompletedOnboarding = false.obs;
  final RxBool isAppReadyForUpgrader = false.obs;

  @override
  void onInit() {
    super.onInit();
    _loadLaunchState();
  }

  void _loadLaunchState() {
    // Check if this is the first launch
    final firstLaunchVal = _box.read(isFirstLaunchKey);
    isFirstLaunch.value = firstLaunchVal ?? true;

    // Check if user has completed onboarding
    final onboardingVal = _box.read(hasCompletedOnboardingKey);
    hasCompletedOnboarding.value = onboardingVal ?? false;
    // If this is the first launch, ensure theme detection happens
    if (isFirstLaunch.value) {
      // theme initialization logic handled by GetMaterialApp or specialized service
    }
  }

  /// Marks the app as no longer being on first launch
  void markFirstLaunchComplete() {
    isFirstLaunch.value = false;
    _box.write(isFirstLaunchKey, false);
    print('First launch marked as complete');
  }

  /// Marks onboarding as completed
  void markOnboardingComplete() {
    hasCompletedOnboarding.value = true;
    _box.write(hasCompletedOnboardingKey, true);
    print('Onboarding marked as complete');
  }

  /// Mark the app as ready for update checks
  void setAppReady() {
    if (!isAppReadyForUpgrader.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isAppReadyForUpgrader.value) {
          isAppReadyForUpgrader.value = true;
          print('App marked as ready for upgrader');
        }
      });
    }
  }

  /// Resets the app to first launch state (useful for testing)
  void resetToFirstLaunch() {
    isFirstLaunch.value = true;
    hasCompletedOnboarding.value = false;
    _box.write(isFirstLaunchKey, true);
    _box.write(hasCompletedOnboardingKey, false);
    print('App reset to first launch state');
  }

  /// Determines the next route after splash screen
  String getNextRoute() {
    if (kIsWeb) {
      // For Web, we prioritize the smart AuthWrapper (which shows Landing Page or Home)
      return AppRoutes.auth;
    }

    if (isFirstLaunch.value) {
      // First time opening the app - show onboarding
      return '/onboarding';
    } else if (!hasCompletedOnboarding.value) {
      // App has been opened before but onboarding not completed - show onboarding
      return '/onboarding';
    } else {
      // App has been opened before and onboarding completed - go to smart auth wrapper
      return AppRoutes.auth;
    }
  }

  /// Checks if onboarding should be shown
  bool get shouldShowOnboarding {
    if (kIsWeb)
      return false; // Web usually doesn't need traditional mobile onboarding
    return isFirstLaunch.value || !hasCompletedOnboarding.value;
  }
}
