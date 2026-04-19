import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class NetworkConfig {
  // Global flag set during app initialization (or via dart-define for immediate availability)
  static bool isPhysicalDevice = const bool.fromEnvironment('IS_PHYSICAL_BRIDGE', defaultValue: false);

  // Helper to safely get env variable
  static String? _getEnv(String key) {
    // 1. Try Build-time Environment variables First (Crucial for Web)
    // String.fromEnvironment requires a constant string literal.
    // We explicitly check the known keys used in the app:
    String fromEnv = '';
    if (key == 'LOCALHOST_URL')
      fromEnv = const String.fromEnvironment('LOCALHOST_URL');
    if (key == 'LOCAL_IP_URL')
      fromEnv = const String.fromEnvironment('LOCAL_IP_URL');
    if (key == 'BACKEND_URL')
      fromEnv = const String.fromEnvironment('BACKEND_URL');
    if (key == 'USE_HOSTED_SERVER')
      fromEnv = const String.fromEnvironment('USE_HOSTED_SERVER');
    if (key == 'ADMIN_PANEL_URL')
      fromEnv = const String.fromEnvironment('ADMIN_PANEL_URL');

    // Note: String.fromEnvironment returns an empty string if missing
    if (fromEnv.isNotEmpty) return fromEnv;

    // 2. Try DotEnv Runtime variables Second (Used by Mobile/Desktop)
    try {
      if (!dotenv.isInitialized) return null;
      return dotenv.env[key];
    } catch (e) {
      return null;
    }
  }

  // Development configuration - loaded from .env file
  static String get _devLocalhost =>
      _getEnv('LOCALHOST_URL') ?? 'http://localhost:5005';

  static String get _devLocalIP =>
      _getEnv('LOCAL_IP_URL') ?? 'http://192.168.1.108:5005';

  // Production backend URL for web platform
  static const String _productionBackendUrl =
      'https://us-central1-gospeed-hub.cloudfunctions.net/api';

  // Hosted backend URL - loaded from .env file (fallback)
  static String get _hostedURL {
    const fromEnv = String.fromEnvironment('BACKEND_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _getEnv('BACKEND_URL') ?? _productionBackendUrl;
  }

  // Server preference - loaded from .env file (default to local)
  static String get _serverPreference {
    const fromEnv = String.fromEnvironment('USE_HOSTED_SERVER');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _getEnv('USE_HOSTED_SERVER') ?? 'true';
  }

  // Get the backend URL based on server preference
  static String get backendUrl {
    // Check if user wants to use hosted server (primary switch)
    if (_serverPreference.toLowerCase() == 'true') {
      debugPrint('[NETWORK] NetworkConfig: Using hosted server: $_hostedURL');
      return _hostedURL;
    }

    // -------------------------
    // Web platform
    // -------------------------
    if (kIsWeb) {
      debugPrint(
        '[NETWORK] NetworkConfig: Using localhost for web: $_devLocalhost',
      );
      return _devLocalhost;
    }

    // -------------------------
    // Mobile platforms
    // -------------------------
    if (Platform.isAndroid || Platform.isIOS) {
      if (isPhysicalDevice) {
        debugPrint(
          '[NETWORK] NetworkConfig: Physical device detected, using localhost for mobile bridge: $_devLocalhost',
        );
        return _devLocalhost;
      }
      debugPrint(
        '[NETWORK] NetworkConfig: Using local IP for mobile: $_devLocalIP',
      );
      return _devLocalIP;
    }

    // -------------------------
    // Desktop platforms
    // -------------------------
    debugPrint(
      '[NETWORK] NetworkConfig: Using localhost for desktop: $_devLocalhost',
    );
    return _devLocalhost;
  }

  // Get backend URL with environment override
  static String getBackendUrl({String? override}) {
    if (override != null && override.isNotEmpty) {
      return sanitizeUrl(override);
    }
    return backendUrl;
  }

  // =========================
  // Sanitize URLs (replace localhost/local IP as needed)
  // =========================
  static String sanitizeUrl(String url) {
    if (url.isEmpty || !url.startsWith('http')) return url;

    final bool useHosted = _serverPreference.toLowerCase() == 'true';

    // If we are using hosted server, then any local URL (from backend data)
    // should be redirected to the hosted domain
    if (useHosted) {
      if (url.contains('localhost') || url.contains('127.0.0.1')) {
        // We replace the local origin with the hosted backend URL
        // Example: http://localhost:5005/api/mock -> https://fantasy.gilgaltech.com/api/mock
        try {
          final originalUri = Uri.parse(url);
          final hostedUri = Uri.parse(_hostedURL);

          // Use hostedUri as base and only copy path and query from original
          final sanitized = hostedUri
              .replace(
                path: originalUri.path,
                queryParameters: originalUri.queryParameters.isEmpty
                    ? null
                    : originalUri.queryParameters,
              )
              .toString();

          debugPrint(
            '[NETWORK] Hosted Mode: Redirecting local URL to hosted: $url -> $sanitized',
          );
          return sanitized;
        } catch (e) {
          // Fallback if parsing fails - string replacement without port
          final backendDomain = _hostedURL
              .replaceFirst('http://', '')
              .replaceFirst('https://', '')
              .split('/')
              .first;
          return url.replaceAll(
            RegExp(r'(localhost|127\.0\.0\.1):[0-9]+'),
            backendDomain,
          );
        }
      }
      return url;
    }

    // -------------------------
    // LOCAL MODE LOGIC
    // -------------------------
    if (kIsWeb) return url;

    // For mobile emulators in LOCAL mode, localhost needs to be replaced with 10.0.2.2
    // If it's a PHYSICAL device, we assume adb reverse is used, so we keep localhost
    if (Platform.isAndroid || Platform.isIOS) {
      if (!isPhysicalDevice) {
        if (url.contains('localhost')) {
          final sanitized = url.replaceAll('localhost', '10.0.2.2');
          debugPrint(
            '[NETWORK] Local Mode: Sanitizing for emulator: $url -> $sanitized',
          );
          return sanitized;
        }
        if (url.contains('127.0.0.1')) {
          final sanitized = url.replaceAll('127.0.0.1', '10.0.2.2');
          debugPrint(
            '[NETWORK] Local Mode: Sanitizing for emulator: $url -> $sanitized',
          );
          return sanitized;
        }
      } else {
        debugPrint(
          '[NETWORK] Local Mode: Physical device detected, keeping localhost for adb reverse',
        );
      }
    }
    return url;
  }

  // Firebase Emulator configuration
  static const String emulatorHost = 'localhost';
  static const int authEmulatorPort = 9099;
  static const int firestoreEmulatorPort = 8080;
  static const int functionsEmulatorPort = 5001;
  static const int storageEmulatorPort = 9199;

  // Check if we're in development mode
  static bool get isDevelopment => _serverPreference.toLowerCase() != 'true';

  // Get CORS-friendly origin for development
  static String get corsOrigin {
    return '*';
  }

  // Helper method to check which server is being used
  static String get currentServerType => isDevelopment ? 'local' : 'hosted';

  // Helper method to get current server URL
  static String get currentServerUrl => backendUrl;

  // Helper methods to get individual URLs
  static String get localhostUrl => _devLocalhost;
  static String get localIpUrl => _devLocalIP;
  static String get hostedUrl => _hostedURL;

  // Get base URL for image endpoints
  static String get imageBaseUrl => backendUrl;

  // Get API endpoint for mock images
  static String get mockImagesApiUrl {
    final baseUrl = backendUrl;
    final url = '$baseUrl/api/mock/images';
    debugPrint('[DEBUG] NetworkConfig: Base URL: $baseUrl');
    debugPrint('[DEBUG] NetworkConfig: Mock images API URL: $url');
    return url;
  }

  // Get static files endpoint
  static String get staticFilesUrl => '$backendUrl/static';

  // Admin Panel URL
  static String get adminPanelUrl {
    return _getEnv('ADMIN_PANEL_URL') ?? 'https://admin.gospeedhub.com';
  }

  /// Resolve team badge URL from API (full http(s), `images/...`, or `/static/...`).
  static String? resolveTeamLogoUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim();
    String full;
    if (s.startsWith('http://') || s.startsWith('https://')) {
      full = s;
    } else if (s.startsWith('images/')) {
      full = '$staticFilesUrl/$s';
    } else if (s.startsWith('/static/')) {
      full = '${imageBaseUrl}$s';
    } else {
      full = s;
    }
    if (full.startsWith('http://') || full.startsWith('https://')) {
      return sanitizeUrl(full);
    }
    return full;
  }
}
