import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/usage_logging_service.dart';

/// Navigator observer that logs screen views for usage tracking
class UsageLoggingNavigatorObserver extends NavigatorObserver {
  final UsageLoggingService _usageLogging = Get.find<UsageLoggingService>();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _logScreenView(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute != null) {
      _logScreenView(newRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute != null) {
      _logScreenView(previousRoute);
    }
  }

  void _logScreenView(Route<dynamic> route) {
    final routeName = route.settings.name;
    if (routeName != null && routeName.isNotEmpty) {
      // Extract screen name from route (e.g., '/home' -> 'home')
      final screenName = routeName.replaceFirst('/', '').split('/').first;
      if (screenName.isNotEmpty) {
        _usageLogging.logScreenView(screenName);
      }
    }
  }
}







