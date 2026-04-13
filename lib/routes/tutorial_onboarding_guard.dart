import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/auth_service.dart';
import 'app_router.dart';

/// Prevent direct route-entry to onboarding tutorial on web refresh/deep-link.
class TutorialOnboardingGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<AuthService>()) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    final authService = Get.find<AuthService>();
    final user = authService.user.value;
    final gate = authService.firestoreUserGate.value;

    if (user == null) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    // Let AuthWrapper own loading/account-setup flow decisions.
    if (gate.isLoading || !gate.hasReferralProfile) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    // Tutorial route should only render when onboarding is still required.
    if (gate.shouldShowOnboarding) {
      return null;
    }

    return const RouteSettings(name: AppRoutes.home);
  }
}
