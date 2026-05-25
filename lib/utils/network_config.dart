import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Selects the Functions backend URL for the user app.
///
/// URL sources are checked in this order:
/// 1. `--dart-define` values, which are required for Flutter web builds.
/// 2. `.env` values loaded at runtime, which are useful on mobile/desktop.
/// 3. The hosted Functions URL.
///
/// The returned URL is the base of the exported `api` function. Local emulator
/// values should include the Firebase project and function path, for example:
/// `http://127.0.0.1:5001/gospeed-hub/us-central1/api`.
class NetworkConfig {
  // Set during app startup, or passed at build time, when a physical device
  // reaches localhost through a bridge such as adb reverse.
  static bool isPhysicalDevice = const bool.fromEnvironment('IS_PHYSICAL_BRIDGE', defaultValue: false);

  // Reads one of the known environment keys without throwing when dotenv is
  // unavailable. Flutter web can only use compile-time environment values.
  static String? _getEnv(String key) {
    // 1. Try build-time environment variables first.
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

    // 2. Try dotenv runtime variables second.
    try {
      if (!dotenv.isInitialized) return null;
      return dotenv.env[key];
    } catch (e) {
      return null;
    }
  }

  // Local URL used by web and desktop when hosted mode is disabled.
  static String get _devLocalhost =>
      _getEnv('LOCALHOST_URL') ?? 'http://localhost:5005';

  // Local network URL used by mobile devices/emulators when hosted mode is disabled.
  static String get _devLocalIP =>
      _getEnv('LOCAL_IP_URL') ?? 'http://192.168.1.108:5005';

  // Deployed Functions API used when no override is supplied.
  static const String _productionBackendUrl =
      'https://us-central1-gospeed-hub.cloudfunctions.net/api';

  // Hosted backend URL, usually production but overrideable for staging.
  static String get _hostedURL {
    const fromEnv = String.fromEnvironment('BACKEND_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _getEnv('BACKEND_URL') ?? _productionBackendUrl;
  }

  // Defaults to hosted mode so user builds do not accidentally point at a local machine.
  static String get _serverPreference {
    const fromEnv = String.fromEnvironment('USE_HOSTED_SERVER');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _getEnv('USE_HOSTED_SERVER') ?? 'true';
  }

  // Resolves the base backend URL for the current platform and server mode.
  static String get backendUrl {
    // Check if user wants to use hosted server (primary switch)
    if (_serverPreference.toLowerCase() == 'true') {
      debugPrint('[NETWORK] NetworkConfig: Using hosted server: $_hostedURL');
      return _hostedURL;
    }

    // -------------------------
    // Web platform.
    // -------------------------
    if (kIsWeb) {
      debugPrint(
        '[NETWORK] NetworkConfig: Using localhost for web: $_devLocalhost',
      );
      return _devLocalhost;
    }

    // -------------------------
    // Mobile platforms.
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
    // Desktop platforms.
    // -------------------------
    debugPrint(
      '[NETWORK] NetworkConfig: Using localhost for desktop: $_devLocalhost',
    );
    return _devLocalhost;
  }

  // Returns an explicit override when provided; otherwise uses the resolved backend URL.
  static String getBackendUrl({String? override}) {
    if (override != null && override.isNotEmpty) {
      return sanitizeUrl(override);
    }
    return backendUrl;
  }

  // Converts URLs embedded in backend data so they remain reachable on the
  // current platform and server mode.
  static String sanitizeUrl(String url) {
    if (url.isEmpty || !url.startsWith('http')) return url;

    final bool useHosted = _serverPreference.toLowerCase() == 'true';

    // Hosted mode should not leak local origins into image or static URLs.
    if (useHosted) {
      if (url.contains('localhost') || url.contains('127.0.0.1')) {
        // We replace the local origin with the hosted backend URL
       
        try {
          final originalUri = Uri.parse(url);
          final hostedUri = Uri.parse(_hostedURL);

          // Preserve path/query while replacing the origin with the hosted API.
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
          // Fallback when the URL is malformed but still contains a local origin.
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
    // Local mode.
    // -------------------------
    if (kIsWeb) return url;

    // Android emulators reach the host machine through 10.0.2.2. Physical
    // devices keep localhost only when a bridge is active.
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

  // Firebase emulator ports used by app initialization when emulators are enabled.
  static const String emulatorHost = 'localhost';
  static const int authEmulatorPort = 9099;
  static const int firestoreEmulatorPort = 8080;
  static const int functionsEmulatorPort = 5001;
  static const int storageEmulatorPort = 9199;

  // Hosted mode is treated as non-development.
  static bool get isDevelopment => _serverPreference.toLowerCase() != 'true';

  // Used by local tooling that needs an origin value.
  static String get corsOrigin {
    return '*';
  }

  // Human-readable server mode for diagnostics and settings screens.
  static String get currentServerType => isDevelopment ? 'local' : 'hosted';

  // Current resolved API base URL.
  static String get currentServerUrl => backendUrl;

  // Individual configured URLs for UI display or manual diagnostics.
  static String get localhostUrl => _devLocalhost;
  static String get localIpUrl => _devLocalIP;
  static String get hostedUrl => _hostedURL;

  // Base URL used for image endpoints served by the backend.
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
