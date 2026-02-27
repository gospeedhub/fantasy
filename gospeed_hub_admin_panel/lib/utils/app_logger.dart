import '../config/app_config.dart';

/// A centralized logging utility that respects environment settings.
/// In production, logs are suppressed via [AppConfig.enableDebugLogging].
class AppLogger {
  /// Base logging method
  static void log(String message, {String? tag}) {
    if (AppConfig.enableDebugLogging) {
      final logMessage = tag != null ? '[$tag] $message' : message;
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
