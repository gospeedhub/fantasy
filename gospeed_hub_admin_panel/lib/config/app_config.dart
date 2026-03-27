import 'package:flutter/foundation.dart';

class AppConfig {
  static const String appName = 'GoSpeed Hub Admin Panel';
  static const String firebaseProjectId = 'gospeed-hub';

  // Environment selection
  static const bool isProduction =
      kReleaseMode || String.fromEnvironment('ENVIRONMENT') == 'production';

  static const bool useEmulators =
      !isProduction || String.fromEnvironment('ENVIRONMENT') == 'local';

  // Toggle for debug logs - set to false in production to suppress all prints
  static const bool enableDebugLogging = !isProduction;
}
