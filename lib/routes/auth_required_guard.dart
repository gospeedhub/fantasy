import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/auth_service.dart';
import 'app_router.dart';

/// Blocks direct access to authenticated app routes.
class AuthRequiredGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<AuthService>()) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    final authService = Get.find<AuthService>();
    final user = authService.user.value;
    final gate = authService.firestoreUserGate.value;
    final blockedCode = authService.blockedAccountCode.value;

    if (user == null || user.uid.isEmpty) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    if (blockedCode != null && blockedCode.isNotEmpty) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    // Keep onboarding/profile bootstrap in the auth flow coordinator.
    if (gate.isLoading || !gate.hasReferralProfile) {
      return const RouteSettings(name: AppRoutes.auth);
    }

    if (gate.shouldShowOnboarding) {
      return const RouteSettings(name: AppRoutes.tutorialOnboarding);
    }

    return null;
  }
}
