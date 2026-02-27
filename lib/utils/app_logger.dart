import '../config/app_config.dart';

/// Centralized logger for the application.
/// Use this instead of global print() to ensure logs are only shown when enabled.
class AppLogger {
  /// Log a message with an optional tag
  static void log(String message, {String? tag}) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null ? '[$tag] $message' : message;
      // We use standard print here because it's intercepted by runZonedGuarded in main.dart
      // relative to the environment setting.
      print(logMessage);
    }
  }

  /// Log an error message
  static void error(
    String message, {
    dynamic error,
    StackTrace? stackTrace,
    String? tag,
  }) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null
          ? '[$tag] [ERROR] $message'
          : '[ERROR] $message';
      print(logMessage);
      if (error != null) print('Error details: $error');
      if (stackTrace != null) print('Stack trace: $stackTrace');
    }
  }

  /// Log a success message
  static void success(String message, {String? tag}) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null
          ? '[$tag] [SUCCESS] $message'
          : '[SUCCESS] $message';
      print(logMessage);
    }
  }

  /// Log a warning message
  static void warning(String message, {String? tag}) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null
          ? '[$tag] [WARNING] $message'
          : '[WARNING] $message';
      print(logMessage);
    }
  }

  /// Log an info message
  static void info(String message, {String? tag}) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null
          ? '[$tag] [INFO] $message'
          : '[INFO] $message';
      print(logMessage);
    }
  }
}
