import 'package:flutter/foundation.dart';

class AppConfig {
  static const String appName = 'GoSpeed Hub Admin Panel';
  static const String firebaseProjectId = 'fantasy-league-b583f';

  // Environment selection
  static const bool isProduction =
      kReleaseMode || String.fromEnvironment('ENVIRONMENT') == 'production';

  // Toggle for debug logs - set to false in production to suppress all prints
  static const bool enableDebugLogging = !isProduction;
}
